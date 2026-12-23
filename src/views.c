#include "automerge.h"

// View Point Support ----------------------------------------------------------

/**
 * Get AMviewPoint* from an am_view_point external pointer with validation.
 */
static AMviewPoint const *get_view_point(SEXP view_ptr, const char *arg_name) {
    if (TYPEOF(view_ptr) != EXTPTRSXP || !Rf_inherits(view_ptr, "am_view_point")) {
        Rf_error("%s must be an am_view_point object", arg_name);
    }

    AMresult *result = (AMresult *) R_ExternalPtrAddr(view_ptr);
    if (!result) {
        Rf_error("Invalid view point pointer (NULL or freed)");
    }

    AMitem *item = AMresultItem(result);
    AMviewPoint const *view_point = NULL;
    if (!AMitemToViewPoint(item, &view_point) || !view_point) {
        Rf_error("Invalid view point pointer (unexpected item type)");
    }
    return view_point;
}

/**
 * Wrap an AMresult containing a view point as an am_view_point S3 object.
 * The parent document is kept alive via EXTPTR_PROT.
 */
static SEXP wrap_view_point(AMresult *result, SEXP doc_ptr) {
    SEXP view_ptr = PROTECT(R_MakeExternalPtr(result, R_NilValue, doc_ptr));
    R_RegisterCFinalizer(view_ptr, am_result_finalizer);
    Rf_classgets(view_ptr, Rf_mkString("am_view_point"));

    UNPROTECT(1);
    return view_ptr;
}

/**
 * Capture the current view point of a document.
 *
 * R signature: am_view_point(doc)
 *
 * @param doc_ptr External pointer to am_doc
 * @return External pointer with class "am_view_point"
 */
SEXP C_am_view_point(SEXP doc_ptr) {
    AMdoc *doc = get_doc(doc_ptr);

    AMresult *result = AMviewPointCapture(doc);
    CHECK_RESULT(result, AM_VAL_TYPE_VIEW_POINT);

    return wrap_view_point(result, doc_ptr);
}

/**
 * Capture the view point of a document at the given heads.
 *
 * R signature: am_view_at(doc, heads = NULL)
 *
 * @param doc_ptr External pointer to am_doc
 * @param heads R list of raw vectors (change hashes), or R_NilValue for the
 *              view of the empty document
 * @return External pointer with class "am_view_point"
 */
SEXP C_am_view_at(SEXP doc_ptr, SEXP heads) {
    AMdoc *doc = get_doc(doc_ptr);

    AMitems heads_items;
    AMresult *heads_result = NULL;
    AMitems *heads_ptr = resolve_heads(heads, &heads_items, &heads_result);

    AMresult *result = AMviewAt(doc, heads_ptr);
    if (heads_result) AMresultFree(heads_result);

    CHECK_RESULT(result, AM_VAL_TYPE_VIEW_POINT);

    return wrap_view_point(result, doc_ptr);
}

/**
 * Get the heads of a view point.
 *
 * R signature: am_view_heads(view)
 *
 * @param view_ptr External pointer to am_view_point
 * @return List of raw vectors (change hashes)
 */
SEXP C_am_view_heads(SEXP view_ptr) {
    AMviewPoint const *view_point = get_view_point(view_ptr, "view");

    AMresult *result = AMviewPointHeads(view_point);

    if (AMresultStatus(result) != AM_STATUS_OK) {
        CHECK_RESULT(result, AM_VAL_TYPE_CHANGE_HASH);
    }

    AMitems items = AMresultItems(result);
    size_t count = AMitemsSize(&items);

    if (count == 0) {
        AMresultFree(result);
        return Rf_allocVector(VECSXP, 0);
    }

    SEXP heads_list = PROTECT(Rf_allocVector(VECSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        AMbyteSpan hash;
        AMitemToChangeHash(item, &hash);

        SEXP r_hash = Rf_allocVector(RAWSXP, hash.count);
        memcpy(RAW(r_hash), hash.src, hash.count);
        SET_VECTOR_ELT(heads_list, i, r_hash);
    }

    AMresultFree(result);
    UNPROTECT(1);
    return heads_list;
}

// Patch Conversion --------------------------------------------------------------

/**
 * Convert a patch's path items to an R list.
 * Map keys become character strings; 0-based list positions become
 * 1-based integers.
 */
static SEXP patch_path_to_r(AMpatch const *patch) {
    AMresult *path_result = AMpatchPath(patch);

    AMitems items = AMresultItems(path_result);
    size_t count = AMitemsSize(&items);

    SEXP path = PROTECT(Rf_allocVector(VECSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        if (AMitemValType(item) == AM_VAL_TYPE_STR) {
            AMbyteSpan key;
            AMitemToStr(item, &key);
            SET_VECTOR_ELT(path, i, Rf_ScalarString(
                Rf_mkCharLenCE((const char *) key.src, key.count, CE_UTF8)));
        } else {
            uint64_t pos;
            AMitemToUint(item, &pos);
            if (pos >= INT_MAX) {
                AMresultFree(path_result);
                UNPROTECT(1);
                Rf_error("List position too large to represent as R integer");
            }
            SET_VECTOR_ELT(path, i, Rf_ScalarInteger((int) pos + 1));
        }
    }

    AMresultFree(path_result);
    UNPROTECT(1);
    return path;
}

/**
 * Convert a result holding a single value item to an R value.
 * Takes ownership of value_result.
 */
static SEXP first_value_to_r(AMresult *value_result, SEXP doc_ptr) {
    AMitem *item = AMresultItem(value_result);
    if (!item) {
        AMresultFree(value_result);
        return R_NilValue;
    }

    SEXP result_sexp = PROTECT(wrap_am_result(value_result, doc_ptr));
    SEXP value = PROTECT(am_item_to_r(item, doc_ptr, result_sexp));

    UNPROTECT(2);
    return value;
}

/**
 * Convert a result holding multiple value items to an R list.
 * Takes ownership of value_result.
 */
static SEXP value_list_to_r(AMresult *value_result, SEXP doc_ptr) {
    AMitems items = AMresultItems(value_result);
    size_t count = AMitemsSize(&items);

    SEXP result_sexp = PROTECT(wrap_am_result(value_result, doc_ptr));
    SEXP list = PROTECT(Rf_allocVector(VECSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        SET_VECTOR_ELT(list, i, am_item_to_r(item, doc_ptr, result_sexp));
    }

    UNPROTECT(2);
    return list;
}

/**
 * Convert a result holding boolean items to an R logical vector.
 * Takes ownership of bool_result.
 */
static SEXP bools_to_r(AMresult *bool_result) {
    AMitems items = AMresultItems(bool_result);
    size_t count = AMitemsSize(&items);

    SEXP logicals = PROTECT(Rf_allocVector(LGLSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        bool flag = false;
        AMitemToBool(item, &flag);
        LOGICAL(logicals)[i] = flag;
    }

    AMresultFree(bool_result);
    UNPROTECT(1);
    return logicals;
}

/**
 * Convert a mark patch's marks to an R list of named lists, matching the
 * shape returned by C_am_marks.
 */
static SEXP patch_marks_to_r(AMpatch const *patch, SEXP doc_ptr) {
    AMresult *marks_result = AMpatchMarks(patch);

    AMitems items = AMresultItems(marks_result);
    size_t count = AMitemsSize(&items);

    SEXP marks_list = PROTECT(Rf_allocVector(VECSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        AMmark const *mark = NULL;
        AMitemToMark(item, &mark);

        AMbyteSpan name_span = AMmarkName(mark);

        AMresult *value_result = AMmarkValue(mark);
        AMitem *value_item = AMresultItem(value_result);

        const char *names[] = {"name", "value", "start", "end", ""};
        SEXP mark_list = PROTECT(Rf_mkNamed(VECSXP, names));
        SET_VECTOR_ELT(mark_list, 0, Rf_ScalarString(
            Rf_mkCharLenCE((const char *) name_span.src, name_span.count, CE_UTF8)));
        SET_VECTOR_ELT(mark_list, 1, am_item_to_r(value_item, doc_ptr, R_NilValue));
        SET_VECTOR_ELT(mark_list, 2, Rf_ScalarInteger((int) AMmarkStart(mark)));
        SET_VECTOR_ELT(mark_list, 3, Rf_ScalarInteger((int) AMmarkEnd(mark)));

        AMresultFree(value_result);

        SET_VECTOR_ELT(marks_list, i, mark_list);
        UNPROTECT(1);
    }

    AMresultFree(marks_result);
    UNPROTECT(1);
    return marks_list;
}

/**
 * Convert the marks active over a splice patch's span to a named R list
 * (mark name -> value), or R_NilValue when no marks are active.
 */
static SEXP splice_marks_to_r(AMpatch const *patch, SEXP doc_ptr) {
    AMresult *marks_result = AMpatchSpliceMarks(patch);

    AMitems items = AMresultItems(marks_result);
    size_t count = AMitemsSize(&items);

    if (count == 0) {
        AMresultFree(marks_result);
        return R_NilValue;
    }

    SEXP marks = PROTECT(Rf_allocVector(VECSXP, count));
    SEXP names = PROTECT(Rf_allocVector(STRSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        AMbyteSpan key;
        if (AMitemKey(item, &key)) {
            SET_STRING_ELT(names, i,
                Rf_mkCharLenCE((const char *) key.src, key.count, CE_UTF8));
        }
        SET_VECTOR_ELT(marks, i, am_item_to_r(item, doc_ptr, R_NilValue));
    }

    Rf_setAttrib(marks, R_NamesSymbol, names);

    AMresultFree(marks_result);
    UNPROTECT(2);
    return marks;
}

/**
 * Convert a single patch to an R named list.
 *
 * Every patch has `path` and `action` elements; the remaining elements
 * depend on the action kind.
 */
static SEXP patch_to_r_list(AMpatch const *patch, SEXP doc_ptr) {
    AMpatchActionKind action = AMpatchAction(patch);

    SEXP path = PROTECT(patch_path_to_r(patch));
    SEXP patch_list = R_NilValue;

    switch (action) {
        case AM_PATCH_ACTION_KIND_PUT_MAP:
        case AM_PATCH_ACTION_KIND_PUT_SEQ: {
            const char *names[] = {"path", "action", "value", "conflict", ""};
            patch_list = PROTECT(Rf_mkNamed(VECSXP, names));
            SET_VECTOR_ELT(patch_list, 0, path);
            SET_VECTOR_ELT(patch_list, 1, Rf_mkString("put"));
            SET_VECTOR_ELT(patch_list, 2,
                           first_value_to_r(AMpatchValue(patch), doc_ptr));
            SET_VECTOR_ELT(patch_list, 3, Rf_ScalarLogical(AMpatchConflict(patch)));
            break;
        }
        case AM_PATCH_ACTION_KIND_INSERT: {
            size_t index = AMpatchIndex(patch);
            if (index >= INT_MAX) {
                UNPROTECT(1);
                Rf_error("List position too large to represent as R integer");
            }
            const char *names[] = {"path", "action", "index", "values", "conflicts", ""};
            patch_list = PROTECT(Rf_mkNamed(VECSXP, names));
            SET_VECTOR_ELT(patch_list, 0, path);
            SET_VECTOR_ELT(patch_list, 1, Rf_mkString("insert"));
            SET_VECTOR_ELT(patch_list, 2, Rf_ScalarInteger((int) index + 1));
            SET_VECTOR_ELT(patch_list, 3,
                           value_list_to_r(AMpatchValues(patch), doc_ptr));
            SET_VECTOR_ELT(patch_list, 4,
                           bools_to_r(AMpatchInsertConflicts(patch)));
            break;
        }
        case AM_PATCH_ACTION_KIND_SPLICE_TEXT: {
            size_t index = AMpatchIndex(patch);
            AMbyteSpan text = AMpatchText(patch);
            if (index >= INT_MAX) {
                UNPROTECT(1);
                Rf_error("Text position too large to represent as R integer");
            }
            const char *names[] = {"path", "action", "index", "value", "marks", ""};
            patch_list = PROTECT(Rf_mkNamed(VECSXP, names));
            SET_VECTOR_ELT(patch_list, 0, path);
            SET_VECTOR_ELT(patch_list, 1, Rf_mkString("splice"));
            SET_VECTOR_ELT(patch_list, 2, Rf_ScalarInteger((int) index));
            SET_VECTOR_ELT(patch_list, 3, Rf_ScalarString(
                Rf_mkCharLenCE((const char *) text.src, text.count, CE_UTF8)));
            SET_VECTOR_ELT(patch_list, 4, splice_marks_to_r(patch, doc_ptr));
            break;
        }
        case AM_PATCH_ACTION_KIND_INCREMENT: {
            int64_t inc = AMpatchIncrement(patch);
            const char *names[] = {"path", "action", "value", ""};
            patch_list = PROTECT(Rf_mkNamed(VECSXP, names));
            SET_VECTOR_ELT(patch_list, 0, path);
            SET_VECTOR_ELT(patch_list, 1, Rf_mkString("increment"));
            SET_VECTOR_ELT(patch_list, 2,
                inc > INT_MAX || inc < INT_MIN ?
                Rf_ScalarReal((double) inc) : Rf_ScalarInteger((int) inc));
            break;
        }
        case AM_PATCH_ACTION_KIND_CONFLICT: {
            const char *names[] = {"path", "action", ""};
            patch_list = PROTECT(Rf_mkNamed(VECSXP, names));
            SET_VECTOR_ELT(patch_list, 0, path);
            SET_VECTOR_ELT(patch_list, 1, Rf_mkString("conflict"));
            break;
        }
        case AM_PATCH_ACTION_KIND_DELETE_MAP: {
            const char *names[] = {"path", "action", ""};
            patch_list = PROTECT(Rf_mkNamed(VECSXP, names));
            SET_VECTOR_ELT(patch_list, 0, path);
            SET_VECTOR_ELT(patch_list, 1, Rf_mkString("delete"));
            break;
        }
        case AM_PATCH_ACTION_KIND_DELETE_SEQ: {
            size_t index = AMpatchIndex(patch);
            size_t length = AMpatchLength(patch);
            if (index >= INT_MAX || length >= INT_MAX) {
                UNPROTECT(1);
                Rf_error("Delete position too large to represent as R integer");
            }
            // List positions are 1-based; text positions are 0-based
            bool is_text = AMpatchObjType(patch) == AM_OBJ_TYPE_TEXT;
            const char *names[] = {"path", "action", "index", "length", ""};
            patch_list = PROTECT(Rf_mkNamed(VECSXP, names));
            SET_VECTOR_ELT(patch_list, 0, path);
            SET_VECTOR_ELT(patch_list, 1, Rf_mkString("delete"));
            SET_VECTOR_ELT(patch_list, 2,
                           Rf_ScalarInteger((int) index + (is_text ? 0 : 1)));
            SET_VECTOR_ELT(patch_list, 3, Rf_ScalarInteger((int) length));
            break;
        }
        case AM_PATCH_ACTION_KIND_MARK: {
            const char *names[] = {"path", "action", "marks", ""};
            patch_list = PROTECT(Rf_mkNamed(VECSXP, names));
            SET_VECTOR_ELT(patch_list, 0, path);
            SET_VECTOR_ELT(patch_list, 1, Rf_mkString("mark"));
            SET_VECTOR_ELT(patch_list, 2, patch_marks_to_r(patch, doc_ptr));
            break;
        }
        default:
            UNPROTECT(1);
            Rf_error("Unsupported patch action: %d", action);
    }

    UNPROTECT(2);
    return patch_list;
}

/**
 * Convert a result holding patch items to an R list of patch lists.
 * Takes ownership of result.
 */
static SEXP patch_result_to_r(AMresult *result, SEXP doc_ptr) {
    if (AMresultStatus(result) != AM_STATUS_OK) {
        CHECK_RESULT(result, AM_VAL_TYPE_PATCH);
    }

    AMitems items = AMresultItems(result);
    size_t count = AMitemsSize(&items);

    SEXP patches_list = PROTECT(Rf_allocVector(VECSXP, count));

    for (size_t i = 0; i < count; i++) {
        AMitem *item = AMitemsNext(&items, 1);
        if (!item) break;

        AMpatch const *patch = NULL;
        if (!AMitemToPatch(item, &patch) || !patch) {
            AMresultFree(result);
            UNPROTECT(1);
            Rf_error("Unexpected item type in diff result");
        }

        SET_VECTOR_ELT(patches_list, i, patch_to_r_list(patch, doc_ptr));
    }

    AMresultFree(result);
    UNPROTECT(1);
    return patches_list;
}

// Diff Operations ---------------------------------------------------------------

/**
 * Compare a document at two view points.
 *
 * R signature: am_diff(doc, before, after)
 *
 * @param doc_ptr External pointer to am_doc
 * @param before_ptr External pointer to am_view_point
 * @param after_ptr External pointer to am_view_point
 * @return List of patches (named lists)
 */
SEXP C_am_diff(SEXP doc_ptr, SEXP before_ptr, SEXP after_ptr) {
    AMdoc *doc = get_doc(doc_ptr);
    AMviewPoint const *before = get_view_point(before_ptr, "before");
    AMviewPoint const *after = get_view_point(after_ptr, "after");

    if (R_ExternalPtrProtected(before_ptr) != doc_ptr ||
        R_ExternalPtrProtected(after_ptr) != doc_ptr) {
        Rf_error("View points must be captured from `doc`");
    }

    AMresult *result = AMdiff(doc, before, after);
    return patch_result_to_r(result, doc_ptr);
}

/**
 * Get the patches accumulated at the document's diff cursor and advance it.
 *
 * R signature: am_diff_incremental(doc)
 *
 * @param doc_ptr External pointer to am_doc
 * @return List of patches (named lists)
 */
SEXP C_am_diff_incremental(SEXP doc_ptr) {
    AMdoc *doc = get_doc(doc_ptr);

    AMresult *result = AMdiffIncremental(doc);
    return patch_result_to_r(result, doc_ptr);
}

/**
 * (Re)start tracking view changes without returning patches.
 *
 * R signature: am_update_diff_cursor(doc)
 *
 * @param doc_ptr External pointer to am_doc
 * @return The document pointer (for chaining)
 */
SEXP C_am_update_diff_cursor(SEXP doc_ptr) {
    AMdoc *doc = get_doc(doc_ptr);

    AMresult *result = AMupdateDiffCursor(doc);
    CHECK_RESULT(result, AM_VAL_TYPE_VOID);

    AMresultFree(result);
    return doc_ptr;
}

/**
 * Stop tracking view changes and erase the diff cursor.
 *
 * R signature: am_reset_diff_cursor(doc)
 *
 * @param doc_ptr External pointer to am_doc
 * @return The document pointer (for chaining)
 */
SEXP C_am_reset_diff_cursor(SEXP doc_ptr) {
    AMdoc *doc = get_doc(doc_ptr);

    AMresult *result = AMresetDiffCursor(doc);
    CHECK_RESULT(result, AM_VAL_TYPE_VOID);

    AMresultFree(result);
    return doc_ptr;
}
