# Attestation and Signature Functions

#' Create a new attested document
#'
#' Creates a document with a fixed attested author: an Ed25519 public key
#' under which all local changes are signed before they are published.
#' Committed changes remain unpublished drafts until a valid signature made
#' with the corresponding secret key is inserted with
#' [am_signatures_insert()].
#'
#' Attested documents do not support the sync protocol ([am_sync()] et
#' al.); transfer their history with [am_save()] / [am_load_attested()] or
#' by merging with another attested document via [am_merge()] instead.
#'
#' @param author Raw vector of 32 bytes: the Ed25519 public key, as returned
#'   by [am_attestation_author()].
#'
#' @return An external pointer to the Automerge document with class
#'   `c("am_doc", "automerge")`.
#'
#' @seealso [am_load_attested()], [am_signing_requests()],
#'   [am_signatures_insert()], [am_attestation_keygen()]
#'
#' @export
#' @examples
#' secret <- am_attestation_keygen()
#' author <- am_attestation_author(secret)
#' doc <- am_doc_create_attested(author)
#'
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#' am_signing_requests(doc)
#'
#' am_close(doc)
#'
am_doc_create_attested <- function(author) {
  .Call(C_am_doc_create_attested, author)
}

#' Load an attested document from binary format
#'
#' Deserializes a document as an attested document with the given author.
#' Use this instead of [am_load()] for documents saved by an attested
#' document: their saved content carries signature proofs that [am_load()]
#' rejects.
#'
#' @param data A raw vector containing a serialized Automerge document.
#' @param author Raw vector of 32 bytes: the Ed25519 public key, as returned
#'   by [am_attestation_author()].
#'
#' @return An external pointer to the Automerge document with class
#'   `c("am_doc", "automerge")`.
#'
#' @seealso [am_doc_create_attested()], [am_load()]
#'
#' @export
#' @examples
#' secret <- am_attestation_keygen()
#' author <- am_attestation_author(secret)
#' doc <- am_doc_create_attested(author)
#'
#' bytes <- am_save(doc)
#' loaded <- am_load_attested(bytes, author)
#'
#' am_close(doc)
#' am_close(loaded)
#'
am_load_attested <- function(data, author) {
  .Call(C_am_load_attested, data, author)
}

#' Get the signing requests of an attested document
#'
#' Returns the locally committed changes awaiting a signature from the
#' document's attested author, each with the exact domain-separated message
#' to sign. Sign `message` with the author's secret key
#' ([am_attestation_sign()] or any Ed25519 signer) and insert the result with
#' [am_signatures_insert()] to publish the change.
#'
#' @inheritParams am_put
#'
#' @return A list of signing requests. Each request is a named list with
#'   elements:
#'   \describe{
#'     \item{`hash`}{Raw vector of 32 bytes: the change hash.}
#'     \item{`message`}{Raw vector of 61 bytes: the domain-separated message
#'       to sign (the ASCII prefix `automerge-change-signature-v1` followed
#'       by the raw hash).}
#'   }
#'   An empty list when no signatures are currently requested; note this does
#'   not imply all changes are published (see
#'   [am_has_unpublished_changes()]).
#'
#' @section Errors:
#' Raises an error of class `"am_error_not_attested"` if `doc` is not an
#' attested document.
#'
#' @seealso [am_signatures_insert()], [am_doc_create_attested()]
#'
#' @export
#' @examples
#' secret <- am_attestation_keygen()
#' doc <- am_doc_create_attested(am_attestation_author(secret))
#'
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#'
#' requests <- am_signing_requests(doc)
#' sigs <- lapply(requests, function(req) am_attestation_sign(req$message, secret))
#' am_signatures_insert(doc, lapply(requests, function(req) req$hash), sigs)
#'
#' am_close(doc)
#'
am_signing_requests <- function(doc) {
  .Call(C_am_signing_requests, doc)
}

#' Insert signatures into a document
#'
#' Verifies externally produced Ed25519 signatures against the recorded
#' author of each targeted change and inserts the valid ones, then publishes
#' all local history proven by the new evidence. Each signature is processed
#' independently: individual failures are reported per entry and never stop
#' later entries.
#'
#' @inheritParams am_put
#' @param hashes A list of raw vectors (change hashes), as found in the
#'   results of [am_signing_requests()].
#' @param signatures A list of raw vectors of 64 bytes (Ed25519 signatures),
#'   positionally matched to `hashes`.
#'
#' @return A list of outcomes, one per input pair. Each outcome is a named
#'   list with elements:
#'   \describe{
#'     \item{`hash`}{Raw vector of 32 bytes: the targeted change hash.}
#'     \item{`status`}{`"stored"` (new evidence retained), `"duplicate"`
#'       (already retained), `"dropped_overflow"` (evidence budget full) or
#'       `"failed"`.}
#'     \item{`error`}{The failure message when `status` is `"failed"`, or
#'       `NULL`.}
#'   }
#'
#' @section Errors:
#' Raises an error of class `"am_error_not_attested"` if `doc` is not an
#' attested document.
#'
#' @seealso [am_signing_requests()], [am_attestation_sign()],
#'   [am_published_heads()]
#'
#' @export
#' @examples
#' secret <- am_attestation_keygen()
#' doc <- am_doc_create_attested(am_attestation_author(secret))
#'
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#' am_has_unpublished_changes(doc)  # TRUE: draft awaits a signature
#'
#' requests <- am_signing_requests(doc)
#' sigs <- lapply(requests, function(req) am_attestation_sign(req$message, secret))
#' outcomes <- am_signatures_insert(doc, lapply(requests, function(req) req$hash), sigs)
#' outcomes[[1]]$status  # "stored"
#'
#' am_has_unpublished_changes(doc)  # FALSE: published
#' am_published_heads(doc)
#'
#' am_close(doc)
#'
am_signatures_insert <- function(doc, hashes, signatures) {
  .Call(C_am_signatures_insert, doc, hashes, signatures)
}

#' Generate an Ed25519 secret key for attestation
#'
#' Generates a random 32-byte secret key. The matching public key, derived
#' with [am_attestation_author()], is the author identity of an attested
#' document (see [am_doc_create_attested()]).
#'
#' @return A raw vector of 32 bytes (the secret key). Keep it secret: anyone
#'   holding it can sign changes as the corresponding author.
#'
#' @seealso [am_attestation_author()], [am_attestation_sign()],
#'   [am_doc_create_attested()]
#'
#' @export
#' @examples
#' secret <- am_attestation_keygen()
#' author <- am_attestation_author(secret)
#' length(secret)  # 32
#' length(author)  # 32
#'
am_attestation_keygen <- function() {
  .Call(C_am_attestation_keygen)
}

#' Derive the author identity of an attestation secret key
#'
#' Derives the Ed25519 public key of a secret key. The public key is the
#' author identity under which an attested document commits and against
#' which its signatures are verified.
#'
#' @param secret Raw vector of 32 bytes, as returned by
#'   [am_attestation_keygen()].
#'
#' @return A raw vector of 32 bytes (the Ed25519 public key).
#'
#' @seealso [am_attestation_keygen()], [am_doc_create_attested()]
#'
#' @export
#' @examples
#' secret <- am_attestation_keygen()
#' author <- am_attestation_author(secret)
#' identical(am_attestation_author(secret), author)  # TRUE: deterministic
#'
am_attestation_author <- function(secret) {
  .Call(C_am_attestation_author, secret)
}

#' Sign a message with an attestation secret key
#'
#' Produces an Ed25519 signature over arbitrary message bytes, typically the
#' `message` element of a signing request from [am_signing_requests()]. A
#' convenience for keeping the whole attestation flow in R; signatures
#' produced by any external Ed25519 signer are accepted by
#' [am_signatures_insert()] and [am_attestation_verify()] equally.
#'
#' @param message Raw vector (message bytes).
#' @param secret Raw vector of 32 bytes, as returned by
#'   [am_attestation_keygen()].
#'
#' @return A raw vector of 64 bytes (the Ed25519 signature).
#'
#' @seealso [am_attestation_verify()], [am_signing_requests()],
#'   [am_signatures_insert()]
#'
#' @export
#' @examples
#' secret <- am_attestation_keygen()
#' sig <- am_attestation_sign(charToRaw("hello"), secret)
#' length(sig)  # 64
#'
am_attestation_sign <- function(message, secret) {
  .Call(C_am_attestation_sign, message, secret)
}

#' Verify a signature over a change hash
#'
#' Verifies an Ed25519 signature over the domain-separated signing message
#' of a change hash: the same bytes [am_signing_requests()] returns as
#' `message`. Verification checks only the key, hash and signature; it does
#' not validate a change's contents or its actor-to-author binding.
#'
#' @param author Raw vector of 32 bytes: the Ed25519 public key, as returned
#'   by [am_attestation_author()].
#' @param hash Raw vector of 32 bytes (a change hash).
#' @param signature Raw vector of 64 bytes (an Ed25519 signature).
#'
#' @return `TRUE` if the signature is valid for `hash` under `author`,
#'   `FALSE` otherwise.
#'
#' @seealso [am_attestation_sign()], [am_signing_requests()]
#'
#' @export
#' @examples
#' secret <- am_attestation_keygen()
#' author <- am_attestation_author(secret)
#' doc <- am_doc_create_attested(author)
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#'
#' req <- am_signing_requests(doc)[[1]]
#' sig <- am_attestation_sign(req$message, secret)
#' am_attestation_verify(author, req$hash, sig)  # TRUE
#'
#' am_close(doc)
#'
am_attestation_verify <- function(author, hash, signature) {
  .Call(C_am_attestation_verify, author, hash, signature)
}
