# Author Identity and Masking Functions

#' Fork a document for use by a different author
#'
#' Creates a fork of a document whose local identity is `author`. An author
#' is a free-form byte string identifying a person (as opposed to an actor
#' ID, which identifies a device or replica). The author is recorded in the
#' fork's changes and propagates to other documents when they are merged or
#' synced.
#'
#' @inheritParams am_put
#' @param author Author identity. A character string (its bytes are used) or
#'   a raw vector.
#'
#' @return An external pointer to the forked document with class
#'   `c("am_doc", "automerge")`.
#'
#' @seealso [am_fork()], [am_author()], [am_authors()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#'
#' fork <- am_fork_author(doc, "alice")
#' am_put(fork, AM_ROOT, "from_alice", TRUE)
#' am_commit(fork)
#'
#' am_close(doc)
#' am_close(fork)
#'
am_fork_author <- function(doc, author) {
  .Call(C_am_fork_author, doc, author)
}

#' Get the author identities recorded in a document
#'
#' Returns every author recorded in a document: the local author (if any)
#' and the authors of all merged or synced changes.
#'
#' @inheritParams am_fork_author
#'
#' @return A list of raw vectors (author bytes), or an empty list if no
#'   authors are recorded.
#'
#' @seealso [am_author()], [am_author_hex()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' fork <- am_fork_author(doc, "alice")
#' am_put(fork, AM_ROOT, "key", "value")
#' am_commit(fork)
#' am_merge(doc, fork)
#'
#' authors <- am_authors(doc)
#' rawToChar(authors[[1]])  # "alice"
#'
#' am_close(doc)
#' am_close(fork)
#'
am_authors <- function(doc) {
  .Call(C_am_authors, doc)
}

#' Get the local author identity of a document
#'
#' Returns the author identity a document commits under, or `NULL` if it has
#' none (the default for documents created with [am_create()]).
#'
#' @inheritParams am_fork_author
#'
#' @return A raw vector (author bytes), or `NULL` if the document has no
#'   local author.
#'
#' @seealso [am_fork_author()], [am_author_hex()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_author(doc)  # NULL
#'
#' fork <- am_fork_author(doc, "alice")
#' rawToChar(am_author(fork))  # "alice"
#'
#' am_close(doc)
#' am_close(fork)
#'
am_author <- function(doc) {
  .Call(C_am_author, doc)
}

#' Get the author associated with an actor
#'
#' Looks up the author identity recorded for an actor ID, or `NULL` if the
#' actor has no associated author.
#'
#' @inheritParams am_put
#' @param actor_id Actor ID as returned by [am_get_actor()]: a raw vector or
#'   hex string.
#'
#' @return A raw vector (author bytes), or `NULL` if the actor has no
#'   associated author.
#'
#' @seealso [am_actors_for_author()], [am_get_actor()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' fork <- am_fork_author(doc, "alice")
#' am_put(fork, AM_ROOT, "key", "value")
#' am_commit(fork)
#' am_merge(doc, fork)
#'
#' rawToChar(am_author_for_actor(doc, am_get_actor(fork)))  # "alice"
#'
#' am_close(doc)
#' am_close(fork)
#'
am_author_for_actor <- function(doc, actor_id) {
  .Call(C_am_author_for_actor, doc, actor_id)
}

#' Get the actors associated with an author
#'
#' Looks up all actor IDs recorded for an author identity. Each author
#' typically corresponds to several actors (one per device or replica).
#'
#' @inheritParams am_fork_author
#'
#' @return A list of raw vectors (actor ID bytes), or an empty list if the
#'   author is not recorded in the document.
#'
#' @seealso [am_author_for_actor()], [am_authors()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' fork <- am_fork_author(doc, "alice")
#' am_put(fork, AM_ROOT, "key", "value")
#' am_commit(fork)
#' am_merge(doc, fork)
#'
#' am_actors_for_author(doc, "alice")
#'
#' am_close(doc)
#' am_close(fork)
#'
am_actors_for_author <- function(doc, author) {
  .Call(C_am_actors_for_author, doc, author)
}

#' Mask an author's changes
#'
#' Hides an author's changes from reads while they remain recorded in the
#' document and continue to sync. Use [am_author_reveal()] to make them
#' visible again.
#'
#' @inheritParams am_fork_author
#' @param heads `NULL` (default) to mask all of the author's changes, or a
#'   list of raw vectors (change hashes) to mask only the author's changes
#'   after those heads.
#'
#' @return The document `doc` (invisibly).
#'
#' @seealso [am_author_reveal()], [am_author_is_masked()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' fork <- am_fork_author(doc, "alice")
#' am_put(fork, AM_ROOT, "secret", "hidden")
#' am_commit(fork)
#' am_merge(doc, fork)
#'
#' doc$secret  # "hidden"
#' am_author_mask(doc, "alice")
#' doc$secret  # NULL (masked)
#' am_author_reveal(doc, "alice")
#' doc$secret  # "hidden" again
#'
#' am_close(doc)
#' am_close(fork)
#'
am_author_mask <- function(doc, author, heads = NULL) {
  invisible(.Call(C_am_author_mask, doc, author, heads))
}

#' Reveal a masked author's changes
#'
#' Makes all changes of a previously masked author visible again. See
#' [am_author_mask()].
#'
#' @inheritParams am_fork_author
#'
#' @return The document `doc` (invisibly).
#'
#' @seealso [am_author_mask()], [am_author_is_masked()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_author_reveal(doc, "alice")
#' am_author_is_masked(doc, "alice")  # FALSE
#'
#' am_close(doc)
#'
am_author_reveal <- function(doc, author) {
  invisible(.Call(C_am_author_reveal, doc, author))
}

#' Test whether an author is masked
#'
#' Reports whether an author's changes are currently hidden by
#' [am_author_mask()].
#'
#' @inheritParams am_fork_author
#'
#' @return `TRUE` if the author is masked, otherwise `FALSE`.
#'
#' @seealso [am_author_mask()], [am_author_reveal()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_author_is_masked(doc, "alice")  # FALSE
#'
#' am_author_mask(doc, "alice")
#' am_author_is_masked(doc, "alice")  # TRUE
#'
#' am_close(doc)
#'
am_author_is_masked <- function(doc, author) {
  .Call(C_am_author_is_masked, doc, author)
}

#' Encode an author identity as a hex string
#'
#' Formats author bytes as a hexadecimal string, mirroring how actor IDs are
#' conventionally displayed by [am_get_actor_hex()].
#'
#' @inheritParams am_fork_author
#'
#' @return A character string: the hex encoding of the author bytes.
#'
#' @seealso [am_author()], [am_authors()], [am_get_actor_hex()]
#'
#' @export
#' @examples
#' am_author_hex("alice")  # "616c696365"
#'
am_author_hex <- function(author) {
  if (is.character(author) && length(author) == 1L) {
    author <- charToRaw(author)
  }
  if (!is.raw(author)) {
    stop("author must be a character string or a raw vector")
  }
  paste(format(author), collapse = "")
}
