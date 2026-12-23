# Fragment Functions (EXPERIMENTAL)

#' Get the fragments covering a document's history
#'
#' Returns the fragments covering the document's history at the given levels,
#' ordered oldest to newest. A fragment is a section of the document's change
#' graph identified by its head hash; a level-0 fragment is a single loose
#' change, while higher levels are hash-hardened fragments each covering many
#' changes. Bundled with [am_bundle_fragments()], fragments provide partial
#' replication: exactly the history a peer is missing, verifiable chunk by
#' chunk.
#'
#' EXPERIMENTAL: this API may change or be removed without warning, mirroring
#' the upstream automerge API.
#'
#' @inheritParams am_put
#' @param min_level,max_level Inclusive bounds on the hash-hardness level of
#'   the fragments to return. The default `0` to `Inf` selects a cover of the
#'   whole history at all levels.
#'
#' @return A list of fragment descriptors. Each descriptor is a named list
#'   with elements:
#'   \describe{
#'     \item{`head`}{Raw vector of 32 bytes: the change hash identifying the
#'       fragment.}
#'     \item{`level`}{Integer: the hash-hardness level of the head; `0` for a
#'       loose change.}
#'     \item{`members`}{List of raw vectors: the change hashes the fragment
#'       covers, including its head.}
#'     \item{`boundary`}{List of raw vectors: the maximal strict ancestors at
#'       or above the fragment's level, whose combined causal past is excluded
#'       from `members`.}
#'     \item{`checkpoints`}{List of raw vectors: the fragment's non-zero-level
#'       members strictly below its own level.}
#'   }
#'
#' @seealso [am_fragments_since()], [am_get_fragment()],
#'   [am_bundle_fragments()], [am_apply_fragments()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#'
#' fragments <- am_fragments(doc)
#' fragments[[1]]$level  # 0: a single loose change
#'
#' am_close(doc)
#'
am_fragments <- function(doc, min_level = 0, max_level = Inf) {
  .Call(C_am_fragments, doc, min_level, max_level)
}

#' Get the fragments covering changes published since given heads
#'
#' Returns the fragments covering the changes published since `heads` at the
#' given levels, ordered oldest to newest. A covering fragment is included
#' whole whenever any of its members lies outside the causal past of `heads`.
#' In an attested document this selects from the published cover only
#' (excluding unpublished drafts); pass heads obtained from
#' [am_published_heads()]. In an unattested document all applied changes are
#' treated as published.
#'
#' EXPERIMENTAL: this API may change or be removed without warning, mirroring
#' the upstream automerge API.
#'
#' @inheritParams am_put
#' @inheritParams am_fragments
#' @param heads A list of raw vectors (change hashes) marking what the peer
#'   already has, or `NULL` (default) for the empty document, i.e. all
#'   fragments.
#'
#' @return A list of fragment descriptors, as documented for
#'   [am_fragments()].
#'
#' @seealso [am_fragments()], [am_bundle_fragments()],
#'   [am_apply_fragments()], [am_published_heads()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_put(doc, AM_ROOT, "a", 1)
#' am_commit(doc)
#' heads <- am_get_heads(doc)
#'
#' am_put(doc, AM_ROOT, "b", 2)
#' am_commit(doc)
#'
#' am_fragments_since(doc, heads)  # only the "b" change
#'
#' am_close(doc)
#'
am_fragments_since <- function(
  doc,
  heads = NULL,
  min_level = 0,
  max_level = Inf
) {
  .Call(C_am_fragments_since, doc, heads, min_level, max_level)
}

#' Get the fragment of a document with the given head hash
#'
#' EXPERIMENTAL: this API may change or be removed without warning, mirroring
#' the upstream automerge API.
#'
#' @inheritParams am_put
#' @param head Raw vector of 32 bytes (a change hash).
#'
#' @return A fragment descriptor, as documented for [am_fragments()], or
#'   `NULL` when the document has no fragment with head `head`.
#'
#' @seealso [am_fragments()], [am_fragments_since()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#'
#' fragment <- am_fragments(doc)[[1]]
#' am_get_fragment(doc, fragment$head)
#'
#' am_close(doc)
#'
am_get_fragment <- function(doc, head) {
  .Call(C_am_get_fragment, doc, head)
}

#' Encode fragments as bytes for transfer
#'
#' Encodes each fragment as bytes, either as a single change (level-0
#' fragments with one member) or as a bundle. In an attested document each
#' content chunk is immediately followed by its complete signature chunk.
#' Apply the bytes to a peer document with [am_apply_fragments()].
#'
#' Note that fragments transfer only between documents of the same
#' attestation kind: bundles from an attested document carry signatures that
#' unattested documents reject, and attested documents require them.
#'
#' EXPERIMENTAL: this API may change or be removed without warning, mirroring
#' the upstream automerge API.
#'
#' @inheritParams am_put
#' @param fragments A list of fragment descriptors as returned by
#'   [am_fragments()], [am_fragments_since()] or [am_get_fragment()], or of
#'   raw 32-byte head hashes.
#'
#' @return A list of raw vectors, one per fragment, positionally matched to
#'   `fragments`.
#'
#' @section Errors:
#' Raises an error if the document has no fragment with one of the given head
#' hashes.
#'
#' @seealso [am_apply_fragments()], [am_fragments()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#'
#' bytes <- am_bundle_fragments(doc, am_fragments(doc))
#'
#' peer <- am_create()
#' am_apply_fragments(peer, bytes)
#' am_get(peer, AM_ROOT, "key")  # "value"
#'
#' am_close(doc)
#' am_close(peer)
#'
am_bundle_fragments <- function(doc, fragments) {
  .Call(C_am_bundle_fragments, doc, fragments)
}

#' Apply encoded fragment bytes to a document
#'
#' Applies fragment bytes produced by [am_bundle_fragments()] to a document.
#' Each entry holds one change or bundle chunk with an optional trailing
#' signatures chunk. In an attested document each group must carry its own
#' valid proof; in an unattested document any group carrying attached
#' signatures is rejected. Already-applied changes are ignored, so fragments
#' may be re-applied freely.
#'
#' EXPERIMENTAL: this API may change or be removed without warning, mirroring
#' the upstream automerge API.
#'
#' @inheritParams am_put
#' @param fragments A list of raw vectors (encoded fragments), as returned by
#'   [am_bundle_fragments()].
#'
#' @return The document `doc`, invisibly.
#'
#' @seealso [am_bundle_fragments()], [am_fragments_since()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#'
#' peer <- am_create()
#' am_apply_fragments(peer, am_bundle_fragments(doc, am_fragments(doc)))
#' am_get(peer, AM_ROOT, "key")  # "value"
#'
#' am_close(doc)
#' am_close(peer)
#'
am_apply_fragments <- function(doc, fragments) {
  invisible(.Call(C_am_apply_fragments, doc, fragments))
}
