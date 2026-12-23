#include "automerge.h"

/**
 * Check AMresult for errors and validate expected type.
 * This is implemented as a function to be called by the CHECK_RESULT macro.
 *
 * AMresultError() returns AMbyteSpan, with a .src (pointer) and
 * .count (size) fields.
 *
 * @param result The AMresult* to check
 * @param expected_type Expected AMvalType (or AM_VAL_TYPE_VOID to skip type check)
 * @param file Source file name (from __FILE__)
 * @param line Line number (from __LINE__)
 * @return true if result is valid, false otherwise (does not return, calls Rf_error)
 */
void check_result_impl(AMresult *result, AMvalType expected_type,
                       const char *file, int line) {
    AMstatus status = AMresultStatus(result);

    if (status != AM_STATUS_OK) {
        AMbyteSpan err_span = AMresultError(result);

        size_t msg_size = err_span.count < MAX_ERROR_MSG_SIZE ?
                          err_span.count : MAX_ERROR_MSG_SIZE;
        char err_msg[MAX_ERROR_MSG_SIZE + 1];
        memcpy(err_msg, err_span.src, msg_size);
        err_msg[msg_size] = '\0';

        AMresultFree(result);
        Rf_error("Automerge error at %s:%d: %s", file, line, err_msg);
    }

    if (expected_type != AM_VAL_TYPE_VOID) {
        AMitem *item = AMresultItem(result);
        if (!item) {
            AMresultFree(result);
            Rf_error("Type check failed at %s:%d: AMresultItem returned NULL",
                     file, line);
        }
        AMvalType actual_type = AMitemValType(item);
        if (actual_type != expected_type) {
            AMresultFree(result);
            Rf_error("Type mismatch at %s:%d: expected %d, got %d",
                     file, line, expected_type, actual_type);
        }
    }
}

/**
 * Raise a classed "not attested" error (does not return).
 *
 * Signals a condition of class "am_error_not_attested" so R callers can
 * distinguish it from generic automerge errors with tryCatch() or
 * expect_error(class = ...).
 */
void am_stop_not_attested(void) {
    SEXP cond = PROTECT(Rf_allocVector(VECSXP, 2));
    SEXP names = PROTECT(Rf_allocVector(STRSXP, 2));
    SET_STRING_ELT(names, 0, Rf_mkChar("message"));
    SET_STRING_ELT(names, 1, Rf_mkChar("call"));
    Rf_setAttrib(cond, R_NamesSymbol, names);
    SET_VECTOR_ELT(cond, 0, Rf_mkString(AM_NOT_ATTESTED_MSG));
    SET_VECTOR_ELT(cond, 1, R_NilValue);

    SEXP klass = PROTECT(Rf_allocVector(STRSXP, 4));
    SET_STRING_ELT(klass, 0, Rf_mkChar("am_error_not_attested"));
    SET_STRING_ELT(klass, 1, Rf_mkChar("am_error"));
    SET_STRING_ELT(klass, 2, Rf_mkChar("error"));
    SET_STRING_ELT(klass, 3, Rf_mkChar("condition"));
    Rf_setAttrib(cond, R_ClassSymbol, klass);

    SEXP call = PROTECT(Rf_lang2(Rf_install("stop"), cond));
    Rf_eval(call, R_BaseEnv);

    UNPROTECT(4);
}
