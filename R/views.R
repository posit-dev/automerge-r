# View Point and Diff Functions

#' Capture the current view point of a document
#'
#' A view point identifies a position from which a document is read: its
#' current heads together with the write frontier pinned at capture time.
#' Because the frontier is pinned, a captured view point keeps describing the
#' same view after a later [am_author_mask()] or [am_author_reveal()], so
#' [am_diff()] between two captured view points yields exactly the visibility
#' change between them.
#'
#' @inheritParams am_put
#'
#' @return An `am_view_point` object (external pointer) for use with
#'   [am_diff()] and [am_view_heads()].
#'
#' @seealso [am_view_at()], [am_diff()], [am_view_heads()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#'
#' view <- am_view_point(doc)
#' am_view_heads(view)
#'
#' am_close(doc)
#'
am_view_point <- function(doc) {
  .Call(C_am_view_point, doc)
}

#' Capture the view point of a document at the given heads
#'
#' Creates a view point at `heads`, with the write frontier pinned at
#' capture time: like a view point from [am_view_point()], it keeps
#' describing the same view after a later [am_author_mask()] or
#' [am_author_reveal()]. With `heads = NULL` the view is that of the empty
#' document, which makes `am_diff(doc, am_view_at(doc))` a materialization
#' of the current state as patches.
#'
#' @inheritParams am_put
#' @param heads `NULL` (default) for the view of the empty document, or a
#'   list of raw vectors (change hashes) as returned by [am_get_heads()].
#'
#' @return An `am_view_point` object (external pointer) for use with
#'   [am_diff()] and [am_view_heads()].
#'
#' @seealso [am_view_point()], [am_diff()], [am_get_heads()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#' heads <- am_get_heads(doc)
#' am_put(doc, AM_ROOT, "key", "updated")
#' am_commit(doc)
#'
#' # View at the historical heads
#' view <- am_view_at(doc, heads)
#' am_view_heads(view)
#'
#' am_close(doc)
#'
am_view_at <- function(doc, heads = NULL) {
  .Call(C_am_view_at, doc, heads)
}

#' Get the heads of a view point
#'
#' Returns the change hashes identifying the document state a view point
#' reads from. Two view points can share the same heads yet differ in
#' visibility (see [am_view_point()]), so equal heads do not imply an empty
#' [am_diff()].
#'
#' @param view An `am_view_point` object from [am_view_point()] or
#'   [am_view_at()].
#'
#' @return A list of raw vectors (change hashes), or an empty list for the
#'   view of the empty document.
#'
#' @seealso [am_view_point()], [am_get_heads()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#'
#' view <- am_view_point(doc)
#' identical(am_view_heads(view), am_get_heads(doc))  # TRUE
#'
#' am_close(doc)
#'
am_view_heads <- function(view) {
  .Call(C_am_view_heads, view)
}

#' Compare a document at two view points
#'
#' Returns the patches that move a document from the `before` view to the
#' `after` view, describing "what changed?" as structured data. The view
#' points need not be chronological: if `after` precedes `before`, the
#' patches move the document backwards. Both view points must be captured
#' from `doc`.
#'
#' @inheritParams am_put
#' @param before An `am_view_point` object at the beginning of the
#'   comparison.
#' @param after An `am_view_point` object at the end of the comparison.
#'   Defaults to the current view point.
#'
#' @return A list of patches. Each patch is a named list with elements:
#'   \describe{
#'     \item{`path`}{A list of string map keys and integer list positions
#'       (1-based) from the root to the changed property. For `"insert"`,
#'       `"splice"`, `"mark"` and list/text `"delete"` patches the path ends
#'       at the containing object instead.}
#'     \item{`action`}{The kind of change: `"put"`, `"insert"`, `"splice"`,
#'       `"increment"`, `"conflict"`, `"delete"` or `"mark"`.}
#'   }
#'   Plus action-specific elements:
#'   \describe{
#'     \item{`"put"`}{`value` (the new value) and `conflict` (`TRUE` if the
#'       value resolves a conflict).}
#'     \item{`"insert"`}{`index` (1-based position of the first inserted
#'       element), `values` (list of inserted values) and `conflicts`
#'       (logical vector, one per value).}
#'     \item{`"splice"`}{`index` (0-based text position), `value` (inserted
#'       text) and `marks` (named list of active marks, or `NULL`).}
#'     \item{`"increment"`}{`value` (the amount added to the counter, may be
#'       negative).}
#'     \item{`"delete"`}{For deletes from a list or text object, `index`
#'       (position of the first removed element: 1-based for lists, 0-based
#'       for text) and `length` (count of elements removed). Map deletes
#'       carry only `path` and `action`.}
#'     \item{`"mark"`}{`marks` (list of marks, each with `name`, `value`,
#'       `start` and `end`, as in [am_marks()]).}
#'   }
#'
#' @note A diff generally requires a sequential scan of the document's
#'   operations. For repeated observation of a document, use
#'   [am_diff_incremental()], which is cheap.
#'
#' @seealso [am_diff_incremental()], [am_view_point()], [am_view_at()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_put(doc, AM_ROOT, "title", "Todo")
#' am_commit(doc)
#'
#' before <- am_view_point(doc)
#' am_put(doc, AM_ROOT, "done", TRUE)
#' am_commit(doc)
#'
#' am_diff(doc, before)
#' # [[1]]$path: list("done"), $action: "put", $value: TRUE, $conflict: FALSE
#'
#' am_close(doc)
#'
am_diff <- function(doc, before, after = am_view_point(doc)) {
  .Call(C_am_diff, doc, before, after)
}

#' Get accumulated view changes and advance the diff cursor
#'
#' Returns the patches updating the view observed at the document's diff
#' cursor to the current view, then advances the cursor. This is the cheap
#' way to observe a document repeatedly: unlike [am_diff()], no scan of the
#' document's history is needed once tracking is active.
#'
#' Before tracking starts, or after [am_reset_diff_cursor()], the first call
#' falls back to a diff from the empty document to the current view. Call
#' [am_update_diff_cursor()] to start tracking from the current view without
#' returning its patches.
#'
#' @inheritParams am_put
#'
#' @return A list of patches, in the same shape as [am_diff()]; an empty
#'   list when the view has not changed.
#'
#' @seealso [am_diff()], [am_update_diff_cursor()], [am_reset_diff_cursor()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_update_diff_cursor(doc)
#'
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#' am_diff_incremental(doc)  # patches for "key" only
#'
#' am_diff_incremental(doc)  # empty list: nothing changed since
#'
#' am_close(doc)
#'
am_diff_incremental <- function(doc) {
  .Call(C_am_diff_incremental, doc)
}

#' Start tracking view changes without returning patches
#'
#' Sets the document's diff cursor to its current view point, discards any
#' accumulated patches, and begins recording subsequent view changes for
#' [am_diff_incremental()].
#'
#' @inheritParams am_put
#'
#' @return The document `doc` (invisibly).
#'
#' @seealso [am_diff_incremental()], [am_reset_diff_cursor()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#'
#' am_update_diff_cursor(doc)
#' am_diff_incremental(doc)  # empty list: tracking started just now
#'
#' am_close(doc)
#'
am_update_diff_cursor <- function(doc) {
  invisible(.Call(C_am_update_diff_cursor, doc))
}

#' Stop tracking view changes
#'
#' Erases the document's diff cursor and stops recording patches for
#' [am_diff_incremental()]. The next call to [am_diff_incremental()] falls
#' back to a diff from the empty document.
#'
#' @inheritParams am_put
#'
#' @return The document `doc` (invisibly).
#'
#' @seealso [am_diff_incremental()], [am_update_diff_cursor()]
#'
#' @export
#' @examples
#' doc <- am_create()
#' am_put(doc, AM_ROOT, "key", "value")
#' am_commit(doc)
#' am_update_diff_cursor(doc)
#'
#' am_reset_diff_cursor(doc)
#' length(am_diff_incremental(doc)) > 0L  # TRUE: full diff again
#'
#' am_close(doc)
#'
am_reset_diff_cursor <- function(doc) {
  invisible(.Call(C_am_reset_diff_cursor, doc))
}
