#include "automerge.h"

// Attestation and Signature Functions -----------------------------------------

/**
 * Convert an R raw vector to an AMbyteSpan, requiring an exact byte count.
 */
static AMbyteSpan fixed_raw_span(SEXP bytes, size_t expected, const char *arg_name) {
    if (TYPEOF(bytes) != RAWSXP || XLENGTH(bytes) != (R_xlen_t) expected) {
        Rf_error("%s must be a raw vector of %d bytes", arg_name, (int) expected);
    }
    AMbyteSpan span = {.src = RAW(bytes), .count = expected};
    return span;
}

/**
 * Wrap an AMresult containing a document as an am_doc external pointer.
 * Takes ownership of result.
 */
static SEXP wrap_doc_result(AMresult *result) {
    AMitem *item = AMresultItem(result);
    AMdoc *doc = NULL;
    AMitemToDoc(item, &doc);

    am_doc *doc_wrapper = malloc(sizeof(am_doc));
    if (!doc_wrapper) {
        AMresultFree(result);
        Rf_error("Failed to allocate memory for document wrapper");
    }
    doc_wrapper->result = result;
    doc_wrapper->doc = doc;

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
 * Extract a single BYTES item from an AMresult as an R raw vector.
 * Takes ownership of result.
 */
static SEXP bytes_result_to_raw(AMresult *result) {
    AMitem *item = AMresultItem(result);
    AMbyteSpan bytes;
    AMitemToBytes(item, &bytes);

    SEXP r_bytes = Rf_allocVector(RAWSXP, bytes.count);
    memcpy(RAW(r_bytes), bytes.src, bytes.count);

    AMresultFree(result);
    return r_bytes;
}

/**
 * Whether an error result carries the core NotAttested message.
 */
static bool is_not_attested_error(AMresult *result) {
    AMbyteSpan span = AMresultError(result);
    return span.count == strlen(AM_NOT_ATTESTED_MSG) &&
           memcmp(span.src, AM_NOT_ATTESTED_MSG, span.count) == 0;
}

/**
 * Create a new attested document.
 *
 * R signature: am_doc_create_attested(author)
 *
 * @param author Raw vector of 32 bytes (Ed25519 public key)
 * @return External pointer to am_doc
 */
SEXP C_am_doc_create_attested(SEXP author) {
    AMbyteSpan author_span = fixed_raw_span(author, 32, "author");

    AMresult *result = AMcreateAttested(author_span);
    CHECK_RESULT(result, AM_VAL_TYPE_DOC);

    return wrap_doc_result(result);
}

/**
 * Load a document as an attested document.
 *
 * R signature: am_load_attested(data, author)
 *
 * @param data Raw vector containing a serialized document
 * @param author Raw vector of 32 bytes (Ed25519 public key)
 * @return External pointer to am_doc
 */
SEXP C_am_load_attested(SEXP data, SEXP author) {
    if (TYPEOF(data) != RAWSXP) {
        Rf_error("data must be a raw vector");
    }
    AMbyteSpan author_span = fixed_raw_span(author, 32, "author");

    AMresult *result =
        AMloadAttested(RAW(data), (size_t) XLENGTH(data), author_span);
    CHECK_RESULT(result, AM_VAL_TYPE_DOC);

    return wrap_doc_result(result);
}

/**
 * Get the signing requests of an attested document.
 *
 * R signature: am_signing_requests(doc)
 *
 * @param doc_ptr External pointer to am_doc
 * @return List of named lists, each with `hash` (raw, 32 bytes) and
 *         `message` (raw, 61 bytes)
 */
SEXP C_am_signing_requests(SEXP doc_ptr) {
    AMdoc *doc = get_doc(doc_ptr);

    AMresult *result = AMsigningRequests(doc);
    if (AMresultStatus(result) != AM_STATUS_OK) {
        // NotAttested is the only failure mode of signing_requests
        AMresultFree(result);
        am_stop_not_attested();
    }

    AMitems items = AMresultItems(result);
    size_t count = AMitemsSize(&items);

    SEXP requests = PROTECT(Rf_allocVector(VECSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        AMbyteSpan hash;
        AMitemToChangeHash(item, &hash);

        AMresult *msg_result = AMsigningMessage(hash);
        CHECK_RESULT(msg_result, AM_VAL_TYPE_BYTES);
        AMitem *msg_item = AMresultItem(msg_result);
        AMbyteSpan message;
        AMitemToBytes(msg_item, &message);

        SEXP r_hash = PROTECT(Rf_allocVector(RAWSXP, hash.count));
        memcpy(RAW(r_hash), hash.src, hash.count);
        SEXP r_message = PROTECT(Rf_allocVector(RAWSXP, message.count));
        memcpy(RAW(r_message), message.src, message.count);

        const char *names[] = {"hash", "message", ""};
        SEXP request = PROTECT(Rf_mkNamed(VECSXP, names));
        SET_VECTOR_ELT(request, 0, r_hash);
        SET_VECTOR_ELT(request, 1, r_message);
        SET_VECTOR_ELT(requests, i, request);

        AMresultFree(msg_result);
        UNPROTECT(3);
    }

    AMresultFree(result);
    UNPROTECT(1);
    return requests;
}

/**
 * Convert an R list of raw vectors (Ed25519 signatures) to an AMresult of
 * BYTES items. Returns NULL with *n_sigs == 0 for an empty list.
 */
static AMresult *convert_r_sigs_to_amresult(SEXP sigs_list, size_t *n_sigs) {
    if (TYPEOF(sigs_list) != VECSXP) {
        Rf_error("signatures must be a list of raw vectors");
    }

    R_xlen_t n = XLENGTH(sigs_list);
    *n_sigs = (size_t) n;
    if (n == 0) {
        return NULL;
    }

    AMresult *combined = NULL;

    for (R_xlen_t i = 0; i < n; i++) {
        SEXP r_sig = VECTOR_ELT(sigs_list, i);
        if (TYPEOF(r_sig) != RAWSXP || XLENGTH(r_sig) != 64) {
            if (combined) AMresultFree(combined);
            Rf_error("Each signature must be a raw vector of 64 bytes");
        }

        AMresult *item_result = AMitemFromBytes(RAW(r_sig), 64);
        if (!item_result || AMresultStatus(item_result) != AM_STATUS_OK) {
            if (combined) AMresultFree(combined);
            if (item_result) AMresultFree(item_result);
            Rf_error("Invalid signature at index %lld", (long long) i);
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

    return combined;
}

static const char *signature_status_string(AMsignatureInsertStatus status) {
    switch (status) {
        case AM_SIGNATURE_INSERT_STATUS_STORED: return "stored";
        case AM_SIGNATURE_INSERT_STATUS_DUPLICATE: return "duplicate";
        case AM_SIGNATURE_INSERT_STATUS_DROPPED_OVERFLOW: return "dropped_overflow";
        case AM_SIGNATURE_INSERT_STATUS_FAILED: return "failed";
        default: return "invalid";
    }
}

/**
 * Insert externally produced signatures into a document.
 *
 * R signature: am_signatures_insert(doc, hashes, signatures)
 *
 * @param doc_ptr External pointer to am_doc
 * @param hashes List of raw vectors (change hashes)
 * @param signatures List of raw vectors (64-byte signatures)
 * @return List of named lists, each with `hash`, `status` and `error`
 */
SEXP C_am_signatures_insert(SEXP doc_ptr, SEXP hashes, SEXP signatures) {
    AMdoc *doc = get_doc(doc_ptr);

    size_t n_hashes = 0, n_sigs = 0;
    AMresult *hashes_result = convert_r_heads_to_amresult(hashes, &n_hashes);
    AMresult *sigs_result = convert_r_sigs_to_amresult(signatures, &n_sigs);

    if (n_hashes != n_sigs) {
        if (hashes_result) AMresultFree(hashes_result);
        if (sigs_result) AMresultFree(sigs_result);
        Rf_error("hashes and signatures must have the same length");
    }
    if (n_hashes == 0) {
        return Rf_allocVector(VECSXP, 0);
    }

    AMitems hashes_items = AMresultItems(hashes_result);
    AMitems sigs_items = AMresultItems(sigs_result);

    AMresult *result = AMinsertSignatures(doc, &hashes_items, &sigs_items);
    AMresultFree(hashes_result);
    AMresultFree(sigs_result);

    if (AMresultStatus(result) != AM_STATUS_OK) {
        if (is_not_attested_error(result)) {
            AMresultFree(result);
            am_stop_not_attested();
        }
        CHECK_RESULT(result, AM_VAL_TYPE_SIGNATURE_OUTCOME);
    }

    AMitems items = AMresultItems(result);
    size_t count = AMitemsSize(&items);

    SEXP outcomes = PROTECT(Rf_allocVector(VECSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        AMsignatureOutcome const *outcome = NULL;
        if (!AMitemToSignatureOutcome(item, &outcome) || !outcome) {
            AMresultFree(result);
            UNPROTECT(1);
            Rf_error("Unexpected item type in signature outcome result");
        }

        AMresult *hash_result = AMsignatureOutcomeHash(outcome);
        CHECK_RESULT(hash_result, AM_VAL_TYPE_CHANGE_HASH);
        AMitem *hash_item = AMresultItem(hash_result);
        AMbyteSpan hash;
        AMitemToChangeHash(hash_item, &hash);

        SEXP r_hash = PROTECT(Rf_allocVector(RAWSXP, hash.count));
        memcpy(RAW(r_hash), hash.src, hash.count);
        AMresultFree(hash_result);

        AMbyteSpan error = AMsignatureOutcomeError(outcome);

        const char *names[] = {"hash", "status", "error", ""};
        SEXP outcome_list = PROTECT(Rf_mkNamed(VECSXP, names));
        SET_VECTOR_ELT(outcome_list, 0, r_hash);
        SET_VECTOR_ELT(outcome_list, 1,
            Rf_mkString(signature_status_string(AMsignatureOutcomeStatus(outcome))));
        SET_VECTOR_ELT(outcome_list, 2, error.count ?
            Rf_ScalarString(Rf_mkCharLenCE((const char *) error.src, error.count, CE_UTF8)) :
            R_NilValue);
        SET_VECTOR_ELT(outcomes, i, outcome_list);
        UNPROTECT(2);
    }

    AMresultFree(result);
    UNPROTECT(1);
    return outcomes;
}

/**
 * Generate a random Ed25519 secret key for attestation.
 *
 * R signature: am_attestation_keygen()
 *
 * @return Raw vector of 32 bytes (secret key)
 */
SEXP C_am_attestation_keygen(void) {
    AMresult *result = AMattestationKeygen();
    CHECK_RESULT(result, AM_VAL_TYPE_BYTES);

    return bytes_result_to_raw(result);
}

/**
 * Derive the author identity (Ed25519 public key) of a secret key.
 *
 * R signature: am_attestation_author(secret)
 *
 * @param secret Raw vector of 32 bytes (secret key)
 * @return Raw vector of 32 bytes (public key)
 */
SEXP C_am_attestation_author(SEXP secret) {
    AMbyteSpan secret_span = fixed_raw_span(secret, 32, "secret");

    AMresult *result = AMattestationAuthor(secret_span);
    CHECK_RESULT(result, AM_VAL_TYPE_BYTES);

    return bytes_result_to_raw(result);
}

/**
 * Sign a message with an Ed25519 secret key.
 *
 * R signature: am_attestation_sign(message, secret)
 *
 * @param message Raw vector (message bytes)
 * @param secret Raw vector of 32 bytes (secret key)
 * @return Raw vector of 64 bytes (signature)
 */
SEXP C_am_attestation_sign(SEXP message, SEXP secret) {
    if (TYPEOF(message) != RAWSXP) {
        Rf_error("message must be a raw vector");
    }
    AMbyteSpan message_span = {.src = RAW(message), .count = (size_t) XLENGTH(message)};
    AMbyteSpan secret_span = fixed_raw_span(secret, 32, "secret");

    AMresult *result = AMattestationSign(message_span, secret_span);
    CHECK_RESULT(result, AM_VAL_TYPE_BYTES);

    return bytes_result_to_raw(result);
}

/**
 * Verify an Ed25519 signature over a change hash's signing message.
 *
 * R signature: am_attestation_verify(author, hash, signature)
 *
 * @param author Raw vector of 32 bytes (Ed25519 public key)
 * @param hash Raw vector of 32 bytes (change hash)
 * @param signature Raw vector of 64 bytes
 * @return TRUE if the signature is valid, FALSE otherwise
 */
SEXP C_am_attestation_verify(SEXP author, SEXP hash, SEXP signature) {
    AMbyteSpan author_span = fixed_raw_span(author, 32, "author");
    AMbyteSpan hash_span = fixed_raw_span(hash, 32, "hash");
    AMbyteSpan sig_span = fixed_raw_span(signature, 64, "signature");

    AMresult *result = AMverifySignature(author_span, hash_span, sig_span);
    CHECK_RESULT(result, AM_VAL_TYPE_BOOL);

    AMitem *item = AMresultItem(result);
    bool valid = false;
    AMitemToBool(item, &valid);

    AMresultFree(result);
    return Rf_ScalarLogical(valid);
}
