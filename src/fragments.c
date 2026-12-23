#include "automerge.h"

// Fragment Conversion ---------------------------------------------------------

/**
 * Convert a result holding change hash items to an R list of raw vectors.
 * Takes ownership of result.
 */
static SEXP change_hash_result_to_r_list(AMresult *result) {
    AMitems items = AMresultItems(result);
    size_t count = AMitemsSize(&items);

    SEXP list = PROTECT(Rf_allocVector(VECSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        AMbyteSpan hash;
        AMitemToChangeHash(item, &hash);

        SEXP r_hash = Rf_allocVector(RAWSXP, hash.count);
        memcpy(RAW(r_hash), hash.src, hash.count);
        SET_VECTOR_ELT(list, i, r_hash);
    }

    AMresultFree(result);
    UNPROTECT(1);
    return list;
}

/**
 * Convert a single fragment to an R named list with elements `head`, `level`,
 * `members`, `boundary` and `checkpoints`.
 */
static SEXP fragment_to_r_list(AMfragment const *fragment) {
    AMresult *head_result = AMfragmentHead(fragment);
    CHECK_RESULT(head_result, AM_VAL_TYPE_CHANGE_HASH);
    AMitem *head_item = AMresultItem(head_result);
    AMbyteSpan head;
    AMitemToChangeHash(head_item, &head);

    SEXP r_head = PROTECT(Rf_allocVector(RAWSXP, head.count));
    memcpy(RAW(r_head), head.src, head.count);
    AMresultFree(head_result);

    size_t level = AMfragmentLevel(fragment);
    if (level >= INT_MAX) {
        UNPROTECT(1);
        Rf_error("Fragment level too large to represent as R integer");
    }

    const char *names[] = {"head", "level", "members", "boundary", "checkpoints", ""};
    SEXP frag = PROTECT(Rf_mkNamed(VECSXP, names));
    SET_VECTOR_ELT(frag, 0, r_head);
    SET_VECTOR_ELT(frag, 1, Rf_ScalarInteger((int) level));
    SET_VECTOR_ELT(frag, 2, change_hash_result_to_r_list(AMfragmentMembers(fragment)));
    SET_VECTOR_ELT(frag, 3, change_hash_result_to_r_list(AMfragmentBoundary(fragment)));
    SET_VECTOR_ELT(frag, 4, change_hash_result_to_r_list(AMfragmentCheckpoints(fragment)));

    UNPROTECT(2);
    return frag;
}

/**
 * Convert a result holding fragment items to an R list of fragment lists.
 * Takes ownership of result.
 */
static SEXP fragment_result_to_r(AMresult *result) {
    if (AMresultStatus(result) != AM_STATUS_OK) {
        CHECK_RESULT(result, AM_VAL_TYPE_FRAGMENT);
    }

    AMitems items = AMresultItems(result);
    size_t count = AMitemsSize(&items);

    SEXP list = PROTECT(Rf_allocVector(VECSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        AMfragment const *fragment = NULL;
        if (!AMitemToFragment(item, &fragment) || !fragment) {
            AMresultFree(result);
            UNPROTECT(1);
            Rf_error("Unexpected item type in fragment result");
        }

        SET_VECTOR_ELT(list, i, fragment_to_r_list(fragment));
    }

    AMresultFree(result);
    UNPROTECT(1);
    return list;
}

// Fragment Operations ---------------------------------------------------------

/**
 * Convert an R numeric level bound to size_t; non-finite values select the
 * unbounded maximum level.
 */
static size_t r_to_level(SEXP level, const char *arg_name) {
    double value = Rf_asReal(level);
    if (R_IsNA(value) || value < 0 || floor(value) != value) {
        Rf_error("%s must be a non-negative integer", arg_name);
    }
    if (!R_FINITE(value) || value >= (double) SIZE_MAX) {
        return SIZE_MAX;
    }
    return (size_t) value;
}

/**
 * Get the fragments covering a document's history.
 *
 * R signature: am_fragments(doc, min_level, max_level)
 *
 * @param doc_ptr External pointer to am_doc
 * @param min_level Minimum fragment level (inclusive)
 * @param max_level Maximum fragment level (inclusive)
 * @return List of fragment descriptors (named lists)
 */
SEXP C_am_fragments(SEXP doc_ptr, SEXP min_level, SEXP max_level) {
    AMdoc *doc = get_doc(doc_ptr);

    size_t min_lvl = r_to_level(min_level, "min_level");
    size_t max_lvl = r_to_level(max_level, "max_level");
    if (min_lvl > max_lvl) {
        Rf_error("min_level must not exceed max_level");
    }

    AMresult *result = AMfragments(doc, min_lvl, max_lvl);
    return fragment_result_to_r(result);
}

/**
 * Get the fragments covering the changes published since the given heads.
 *
 * R signature: am_fragments_since(doc, heads, min_level, max_level)
 *
 * @param doc_ptr External pointer to am_doc
 * @param heads R list of raw vectors (change hashes), or R_NilValue for the
 *              empty document
 * @param min_level Minimum fragment level (inclusive)
 * @param max_level Maximum fragment level (inclusive)
 * @return List of fragment descriptors (named lists)
 */
SEXP C_am_fragments_since(SEXP doc_ptr, SEXP heads, SEXP min_level, SEXP max_level) {
    AMdoc *doc = get_doc(doc_ptr);

    size_t min_lvl = r_to_level(min_level, "min_level");
    size_t max_lvl = r_to_level(max_level, "max_level");
    if (min_lvl > max_lvl) {
        Rf_error("min_level must not exceed max_level");
    }

    AMitems heads_items;
    AMresult *heads_result = NULL;
    AMitems *heads_ptr = resolve_heads(heads, &heads_items, &heads_result);

    AMresult *result = AMfragmentsSince(doc, heads_ptr, min_lvl, max_lvl);
    if (heads_result) AMresultFree(heads_result);

    return fragment_result_to_r(result);
}

/**
 * Get the fragment of a document with the given head hash.
 *
 * R signature: am_get_fragment(doc, head)
 *
 * @param doc_ptr External pointer to am_doc
 * @param head Raw vector of 32 bytes (change hash)
 * @return A fragment descriptor (named list), or R_NilValue when the
 *         document has no such fragment
 */
SEXP C_am_get_fragment(SEXP doc_ptr, SEXP head) {
    AMdoc *doc = get_doc(doc_ptr);

    if (TYPEOF(head) != RAWSXP || XLENGTH(head) != 32) {
        Rf_error("head must be a raw vector of 32 bytes (a change hash)");
    }
    AMbyteSpan head_span = {.src = RAW(head), .count = 32};

    AMresult *result = AMgetFragment(doc, head_span);
    if (AMresultStatus(result) != AM_STATUS_OK) {
        CHECK_RESULT(result, AM_VAL_TYPE_FRAGMENT);
    }

    AMitems items = AMresultItems(result);
    if (AMitemsSize(&items) == 0) {
        AMresultFree(result);
        return R_NilValue;
    }

    AMitem *item = AMitemsNext(&items, 1);
    AMfragment const *fragment = NULL;
    if (!item || !AMitemToFragment(item, &fragment) || !fragment) {
        AMresultFree(result);
        Rf_error("Unexpected item type in fragment result");
    }

    SEXP frag = PROTECT(fragment_to_r_list(fragment));
    AMresultFree(result);
    UNPROTECT(1);
    return frag;
}

/**
 * Extract a fragment head hash from an R object: either a raw vector (the
 * head itself) or a fragment descriptor with a `head` element.
 */
static SEXP fragment_head(SEXP elt) {
    if (TYPEOF(elt) == RAWSXP) {
        return elt;
    }
    if (TYPEOF(elt) == VECSXP) {
        SEXP names = Rf_getAttrib(elt, R_NamesSymbol);
        if (TYPEOF(names) == STRSXP) {
            for (R_xlen_t j = 0; j < XLENGTH(names); j++) {
                if (strcmp(CHAR(STRING_ELT(names, j)), "head") == 0) {
                    SEXP head = VECTOR_ELT(elt, j);
                    if (TYPEOF(head) == RAWSXP) {
                        return head;
                    }
                    break;
                }
            }
        }
    }
    Rf_error("fragments must contain fragment descriptors or raw head hashes");
}

/**
 * Encode fragments as bytes for transfer.
 *
 * R signature: am_bundle_fragments(doc, fragments)
 *
 * @param doc_ptr External pointer to am_doc
 * @param fragments R list of fragment descriptors (as returned by
 *                  C_am_fragments) or raw head hashes
 * @return List of raw vectors, one per fragment
 */
SEXP C_am_bundle_fragments(SEXP doc_ptr, SEXP fragments) {
    AMdoc *doc = get_doc(doc_ptr);

    if (TYPEOF(fragments) != VECSXP) {
        Rf_error("fragments must be a list");
    }
    R_xlen_t n = XLENGTH(fragments);
    if (n == 0) {
        return Rf_allocVector(VECSXP, 0);
    }

    SEXP heads_list = PROTECT(Rf_allocVector(VECSXP, n));
    for (R_xlen_t i = 0; i < n; i++) {
        SET_VECTOR_ELT(heads_list, i, fragment_head(VECTOR_ELT(fragments, i)));
    }

    size_t n_heads = 0;
    AMresult *heads_result = convert_r_heads_to_amresult(heads_list, &n_heads);
    UNPROTECT(1);

    AMitems heads_items = AMresultItems(heads_result);
    AMresult *result = AMbundleFragments(doc, &heads_items);
    AMresultFree(heads_result);

    if (AMresultStatus(result) != AM_STATUS_OK) {
        CHECK_RESULT(result, AM_VAL_TYPE_BYTES);
    }

    AMitems items = AMresultItems(result);
    size_t count = AMitemsSize(&items);

    SEXP list = PROTECT(Rf_allocVector(VECSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        AMbyteSpan bytes;
        AMitemToBytes(item, &bytes);

        SEXP r_bytes = Rf_allocVector(RAWSXP, bytes.count);
        memcpy(RAW(r_bytes), bytes.src, bytes.count);
        SET_VECTOR_ELT(list, i, r_bytes);
    }

    AMresultFree(result);
    UNPROTECT(1);
    return list;
}

/**
 * Apply encoded fragment bytes to a document.
 *
 * R signature: am_apply_fragments(doc, fragments)
 *
 * @param doc_ptr External pointer to am_doc
 * @param fragments R list of raw vectors (encoded fragments)
 * @return The document pointer (for chaining)
 */
SEXP C_am_apply_fragments(SEXP doc_ptr, SEXP fragments) {
    AMdoc *doc = get_doc(doc_ptr);

    if (TYPEOF(fragments) != VECSXP) {
        Rf_error("fragments must be a list of raw vectors");
    }
    R_xlen_t n = XLENGTH(fragments);
    if (n == 0) {
        return doc_ptr;
    }

    AMresult *combined = NULL;

    for (R_xlen_t i = 0; i < n; i++) {
        SEXP r_bytes = VECTOR_ELT(fragments, i);
        if (TYPEOF(r_bytes) != RAWSXP) {
            if (combined) AMresultFree(combined);
            Rf_error("fragments must be a list of raw vectors");
        }

        AMresult *item_result = AMitemFromBytes(RAW(r_bytes), (size_t) XLENGTH(r_bytes));
        if (!item_result || AMresultStatus(item_result) != AM_STATUS_OK) {
            if (combined) AMresultFree(combined);
            if (item_result) AMresultFree(item_result);
            Rf_error("Invalid fragment bytes at index %lld", (long long) i);
        }

        if (combined == NULL) {
            combined = item_result;
        } else {
            AMresult *new_combined = AMresultCat(combined, item_result);
            AMresultFree(combined);
            AMresultFree(item_result);
            combined = new_combined;
        }
    }

    AMitems bytes_items = AMresultItems(combined);
    AMresult *result = AMapplyFragments(doc, &bytes_items);
    AMresultFree(combined);

    CHECK_RESULT(result, AM_VAL_TYPE_VOID);
    AMresultFree(result);

    return doc_ptr;
}
