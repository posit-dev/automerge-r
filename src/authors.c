#include "automerge.h"

// Author Identity and Masking Functions ---------------------------------------

/**
 * Convert an R author to an AMbyteSpan.
 *
 * Authors are free-form bytes: a character string contributes its bytes,
 * a raw vector is used directly. The span borrows from the R object and is
 * valid for the duration of the .Call.
 *
 * @param author Character string or raw vector
 * @return AMbyteSpan viewing the author bytes
 */
static AMbyteSpan author_to_span(SEXP author) {
    AMbyteSpan span = {.src = NULL, .count = 0};

    if (TYPEOF(author) == STRSXP && XLENGTH(author) == 1) {
        span.src = (uint8_t const *) CHAR(STRING_ELT(author, 0));
        span.count = strlen((const char *) span.src);
    } else if (TYPEOF(author) == RAWSXP) {
        span.src = RAW(author);
        span.count = (size_t) XLENGTH(author);
    } else {
        Rf_error("author must be a character string or a raw vector");
    }

    if (span.count == 0) {
        Rf_error("author must not be empty");
    }
    return span;
}

/**
 * Fork a document for use by a different author.
 *
 * @param doc_ptr External pointer to am_doc
 * @param author Author identity: character string or raw vector
 * @return External pointer to forked am_doc
 */
SEXP C_am_fork_author(SEXP doc_ptr, SEXP author) {
    AMdoc *doc = get_doc(doc_ptr);
    AMbyteSpan author_span = author_to_span(author);

    AMresult *result = AMforkWithAuthor(doc, author_span);
    CHECK_RESULT(result, AM_VAL_TYPE_DOC);

    AMitem *item = AMresultItem(result);
    AMdoc *forked_doc = NULL;
    AMitemToDoc(item, &forked_doc);

    am_doc *doc_wrapper = malloc(sizeof(am_doc));
    if (!doc_wrapper) {
        AMresultFree(result);
        Rf_error("Failed to allocate memory for forked document wrapper");
    }
    doc_wrapper->result = result;
    doc_wrapper->doc = forked_doc;

    SEXP ext_ptr = PROTECT(R_MakeExternalPtr(doc_wrapper, R_NilValue, R_NilValue));
    R_RegisterCFinalizer(ext_ptr, am_doc_finalizer);

    SEXP class = Rf_allocVector(STRSXP, 2);
    Rf_classgets(ext_ptr, class);
    SET_STRING_ELT(class, 0, Rf_mkChar("am_doc"));
    SET_STRING_ELT(class, 1, Rf_mkChar("automerge"));

    UNPROTECT(1);
    return ext_ptr;
}

/**
 * Get the author identities recorded in a document.
 *
 * @param doc_ptr External pointer to am_doc
 * @return List of raw vectors (author bytes)
 */
SEXP C_am_authors(SEXP doc_ptr) {
    AMdoc *doc = get_doc(doc_ptr);

    AMresult *result = AMgetAuthors(doc);

    if (AMresultStatus(result) != AM_STATUS_OK) {
        CHECK_RESULT(result, AM_VAL_TYPE_BYTES);
    }

    AMitems items = AMresultItems(result);
    size_t count = AMitemsSize(&items);

    if (count == 0) {
        AMresultFree(result);
        return Rf_allocVector(VECSXP, 0);
    }

    SEXP authors_list = PROTECT(Rf_allocVector(VECSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        AMbyteSpan bytes;
        AMitemToBytes(item, &bytes);

        SEXP r_bytes = Rf_allocVector(RAWSXP, bytes.count);
        memcpy(RAW(r_bytes), bytes.src, bytes.count);
        SET_VECTOR_ELT(authors_list, i, r_bytes);
    }

    AMresultFree(result);
    UNPROTECT(1);
    return authors_list;
}

/**
 * Get the local author identity of a document.
 *
 * @param doc_ptr External pointer to am_doc
 * @return Raw vector (author bytes), or NULL if the document has no author
 */
SEXP C_am_author(SEXP doc_ptr) {
    AMdoc *doc = get_doc(doc_ptr);

    AMresult *result = AMgetAuthor(doc);

    if (AMresultStatus(result) != AM_STATUS_OK) {
        CHECK_RESULT(result, AM_VAL_TYPE_BYTES);
    }

    AMitems items = AMresultItems(result);

    if (AMitemsSize(&items) == 0) {
        AMresultFree(result);
        return R_NilValue;
    }

    AMitem *item = AMitemsNext(&items, 1);
    AMbyteSpan bytes;
    AMitemToBytes(item, &bytes);

    SEXP r_bytes = PROTECT(Rf_allocVector(RAWSXP, bytes.count));
    memcpy(RAW(r_bytes), bytes.src, bytes.count);

    AMresultFree(result);
    UNPROTECT(1);
    return r_bytes;
}

/**
 * Get the author identity associated with an actor.
 *
 * @param doc_ptr External pointer to am_doc
 * @param actor_id Character hex string or raw vector
 * @return Raw vector (author bytes), or NULL if the actor has no author
 */
SEXP C_am_author_for_actor(SEXP doc_ptr, SEXP actor_id) {
    AMdoc *doc = get_doc(doc_ptr);

    AMresult *actor_result = NULL;

    if (TYPEOF(actor_id) == STRSXP && XLENGTH(actor_id) == 1) {
        const char *hex_str = CHAR(STRING_ELT(actor_id, 0));
        AMbyteSpan hex_span = {.src = (uint8_t const *) hex_str, .count = strlen(hex_str)};
        actor_result = AMactorIdFromStr(hex_span);
    } else if (TYPEOF(actor_id) == RAWSXP) {
        actor_result = AMactorIdFromBytes(RAW(actor_id), (size_t) XLENGTH(actor_id));
    } else {
        Rf_error("actor_id must be a character string (hex) or raw bytes");
    }
    CHECK_RESULT(actor_result, AM_VAL_TYPE_ACTOR_ID);

    AMitem *actor_item = AMresultItem(actor_result);
    AMactorId const *actor = NULL;
    AMitemToActorId(actor_item, &actor);

    AMresult *result = AMgetAuthorForActor(doc, actor);
    AMresultFree(actor_result);

    if (AMresultStatus(result) != AM_STATUS_OK) {
        CHECK_RESULT(result, AM_VAL_TYPE_BYTES);
    }

    AMitems items = AMresultItems(result);

    if (AMitemsSize(&items) == 0) {
        AMresultFree(result);
        return R_NilValue;
    }

    AMitem *item = AMitemsNext(&items, 1);
    AMbyteSpan bytes;
    AMitemToBytes(item, &bytes);

    SEXP r_bytes = PROTECT(Rf_allocVector(RAWSXP, bytes.count));
    memcpy(RAW(r_bytes), bytes.src, bytes.count);

    AMresultFree(result);
    UNPROTECT(1);
    return r_bytes;
}

/**
 * Get the actor identifiers associated with an author.
 *
 * @param doc_ptr External pointer to am_doc
 * @param author Author identity: character string or raw vector
 * @return List of raw vectors (actor ID bytes)
 */
SEXP C_am_actors_for_author(SEXP doc_ptr, SEXP author) {
    AMdoc *doc = get_doc(doc_ptr);
    AMbyteSpan author_span = author_to_span(author);

    AMresult *result = AMgetActorsForAuthor(doc, author_span);

    if (AMresultStatus(result) != AM_STATUS_OK) {
        CHECK_RESULT(result, AM_VAL_TYPE_ACTOR_ID);
    }

    AMitems items = AMresultItems(result);
    size_t count = AMitemsSize(&items);

    if (count == 0) {
        AMresultFree(result);
        return Rf_allocVector(VECSXP, 0);
    }

    SEXP actors_list = PROTECT(Rf_allocVector(VECSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        AMactorId const *actor_id = NULL;
        AMitemToActorId(item, &actor_id);
        AMbyteSpan bytes = AMactorIdBytes(actor_id);

        SEXP r_bytes = Rf_allocVector(RAWSXP, bytes.count);
        memcpy(RAW(r_bytes), bytes.src, bytes.count);
        SET_VECTOR_ELT(actors_list, i, r_bytes);
    }

    AMresultFree(result);
    UNPROTECT(1);
    return actors_list;
}

/**
 * Mask an author's changes, hiding them from reads.
 *
 * @param doc_ptr External pointer to am_doc
 * @param author Author identity: character string or raw vector
 * @param heads NULL to mask all of the author's changes, or a list of
 *              change hashes (raw vectors) to mask only later changes
 * @return The document pointer (for chaining)
 */
SEXP C_am_author_mask(SEXP doc_ptr, SEXP author, SEXP heads) {
    AMdoc *doc = get_doc(doc_ptr);
    AMbyteSpan author_span = author_to_span(author);

    AMitems heads_items;
    AMresult *heads_result = NULL;
    AMitems *heads_ptr = resolve_heads(heads, &heads_items, &heads_result);

    AMresult *result = AMmaskAuthor(doc, author_span, heads_ptr);
    if (heads_result) AMresultFree(heads_result);

    CHECK_RESULT(result, AM_VAL_TYPE_VOID);

    AMresultFree(result);
    return doc_ptr;
}

/**
 * Reveal all changes of a masked author.
 *
 * @param doc_ptr External pointer to am_doc
 * @param author Author identity: character string or raw vector
 * @return The document pointer (for chaining)
 */
SEXP C_am_author_reveal(SEXP doc_ptr, SEXP author) {
    AMdoc *doc = get_doc(doc_ptr);
    AMbyteSpan author_span = author_to_span(author);

    AMresult *result = AMrevealAuthor(doc, author_span);
    CHECK_RESULT(result, AM_VAL_TYPE_VOID);

    AMresultFree(result);
    return doc_ptr;
}

/**
 * Test whether an author is currently masked.
 *
 * @param doc_ptr External pointer to am_doc
 * @param author Author identity: character string or raw vector
 * @return Logical scalar
 */
SEXP C_am_author_is_masked(SEXP doc_ptr, SEXP author) {
    AMdoc *doc = get_doc(doc_ptr);
    AMbyteSpan author_span = author_to_span(author);

    return Rf_ScalarLogical(AMisAuthorMasked(doc, author_span));
}
