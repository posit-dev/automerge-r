# View Point and Diff Tests

test_that("am_view_point() captures current heads", {
  doc <- local_create()

  empty_view <- am_view_point(doc)
  expect_s3_class(empty_view, "am_view_point")
  expect_equal(am_view_heads(empty_view), list())

  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  view <- am_view_point(doc)
  expect_identical(am_view_heads(view), am_get_heads(doc))
})

test_that("am_view_at() captures historical heads", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)
  heads <- am_get_heads(doc)

  am_put(doc, AM_ROOT, "key", "updated")
  am_commit(doc)

  view <- am_view_at(doc, heads)
  expect_identical(am_view_heads(view), heads)

  # NULL heads gives the view of the empty document
  empty_view <- am_view_at(doc)
  expect_equal(am_view_heads(empty_view), list())
})

test_that("am_diff() reports a map put", {
  doc <- local_create()
  before <- am_view_point(doc)

  am_put(doc, AM_ROOT, "done", TRUE)
  am_commit(doc)

  patches <- am_diff(doc, before)
  expect_length(patches, 1)
  expect_equal(patches[[1]]$path, list("done"))
  expect_equal(patches[[1]]$action, "put")
  expect_true(patches[[1]]$value)
  expect_false(patches[[1]]$conflict)
})

test_that("am_diff() default after is the current view", {
  doc <- local_create()
  before <- am_view_point(doc)
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  expect_equal(am_diff(doc, before), am_diff(doc, before, am_view_point(doc)))
  expect_equal(am_diff(doc, am_view_point(doc)), list())
})

test_that("am_diff() paths traverse nested objects", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "todos", list("a", "b"))
  am_commit(doc)
  before <- am_view_point(doc)

  todos <- am_get(doc, AM_ROOT, "todos")
  am_put(doc, todos, 1L, "updated")
  am_put(doc, AM_ROOT, "meta", list(done = FALSE))
  am_commit(doc)

  patches <- am_diff(doc, before)
  paths <- lapply(patches, `[[`, "path")
  expect_true(any(vapply(paths, identical, logical(1), list("todos", 1L))))
  expect_true(any(vapply(paths, identical, logical(1), list("meta", "done"))))
})

test_that("am_diff() reports list insert and delete", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "items", list("a", "b", "c"))
  am_commit(doc)
  before <- am_view_point(doc)

  items <- am_get(doc, AM_ROOT, "items")
  am_insert(doc, items, 2L, "x")
  am_commit(doc)
  mid <- am_view_point(doc)
  am_delete(doc, items, 1L)
  am_commit(doc)

  insert_patches <- am_diff(doc, before, mid)
  expect_length(insert_patches, 1)
  expect_equal(insert_patches[[1]]$action, "insert")
  expect_equal(insert_patches[[1]]$path, list("items"))
  expect_equal(insert_patches[[1]]$index, 2L)
  expect_equal(insert_patches[[1]]$values, list("x"))
  expect_equal(insert_patches[[1]]$conflicts, FALSE)

  delete_patches <- am_diff(doc, mid)
  expect_length(delete_patches, 1)
  expect_equal(delete_patches[[1]]$action, "delete")
  expect_equal(delete_patches[[1]]$path, list("items"))
  expect_equal(delete_patches[[1]]$index, 1L)
  expect_equal(delete_patches[[1]]$length, 1L)
})

test_that("am_diff() reports text splices", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "text", am_text("Hello"))
  am_commit(doc)
  before <- am_view_point(doc)

  text_obj <- am_get(doc, AM_ROOT, "text")
  am_text_splice(text_obj, 5, 0, " World")
  am_commit(doc)

  patches <- am_diff(doc, before)
  expect_length(patches, 1)
  expect_equal(patches[[1]]$action, "splice")
  expect_equal(patches[[1]]$path, list("text"))
  expect_equal(patches[[1]]$index, 5L)
  expect_equal(patches[[1]]$value, " World")
  expect_null(patches[[1]]$marks)

  # Backwards diff reverts the splice with a text deletion
  back <- am_diff(doc, am_view_point(doc), before)
  expect_length(back, 1)
  expect_equal(back[[1]]$action, "delete")
  expect_equal(back[[1]]$path, list("text"))
  expect_equal(back[[1]]$index, 5L)
  expect_equal(back[[1]]$length, 6L)
})

test_that("am_diff() reports counter increments", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "count", am_counter(5))
  am_commit(doc)
  before <- am_view_point(doc)

  am_counter_increment(doc, AM_ROOT, "count", 3)
  am_commit(doc)

  patches <- am_diff(doc, before)
  expect_length(patches, 1)
  expect_equal(patches[[1]]$action, "increment")
  expect_equal(patches[[1]]$path, list("count"))
  expect_equal(patches[[1]]$value, 3L)
})

test_that("am_diff() flags conflicts", {
  # Deterministic actor IDs make doc2's concurrent value the conflict winner
  doc1 <- local_create("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
  am_put(doc1, AM_ROOT, "x", "a")
  am_commit(doc1)
  doc2 <- local_fork(doc1)
  am_set_actor(doc2, "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb")

  am_put(doc1, AM_ROOT, "x", "b")
  am_commit(doc1)
  am_put(doc2, AM_ROOT, "x", "c")
  am_commit(doc2)

  before <- am_view_point(doc1)
  am_merge(doc1, doc2)

  patches <- am_diff(doc1, before)
  put <- Filter(function(p) p$action == "put", patches)
  expect_length(put, 1)
  expect_equal(put[[1]]$path, list("x"))
  expect_equal(put[[1]]$value, "c")
  expect_true(put[[1]]$conflict)
})

test_that("am_diff() reports marks", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "text", am_text("Hello World"))
  am_commit(doc)
  before <- am_view_point(doc)

  text_obj <- am_get(doc, AM_ROOT, "text")
  am_mark(text_obj, 0, 5, "bold", TRUE)
  am_commit(doc)

  patches <- am_diff(doc, before)
  mark_patches <- Filter(function(p) p$action == "mark", patches)
  expect_length(mark_patches, 1)
  expect_equal(mark_patches[[1]]$path, list("text"))

  marks <- mark_patches[[1]]$marks
  expect_length(marks, 1)
  expect_equal(marks[[1]]$name, "bold")
  expect_true(marks[[1]]$value)
  expect_equal(marks[[1]]$start, 0L)
  expect_equal(marks[[1]]$end, 5L)
})

test_that("am_diff() reports non-boolean mark values", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "text", am_text("Hello World"))
  am_commit(doc)
  before <- am_view_point(doc)

  text_obj <- am_get(doc, AM_ROOT, "text")
  am_mark(text_obj, 6, 11, "link", "https://example.com")
  am_commit(doc)

  mark_patches <- Filter(
    function(p) p$action == "mark",
    am_diff(doc, before)
  )
  marks <- mark_patches[[1]]$marks
  expect_length(marks, 1)
  expect_equal(marks[[1]]$name, "link")
  expect_equal(marks[[1]]$value, "https://example.com")
  expect_equal(marks[[1]]$start, 6L)
  expect_equal(marks[[1]]$end, 11L)
})

test_that("am_diff() reports the marks active over a splice", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "text", am_text("Hello World"))
  am_commit(doc)

  text_obj <- am_get(doc, AM_ROOT, "text")
  am_mark(text_obj, 0, 5, "bold", TRUE)
  am_commit(doc)
  before <- am_view_point(doc)

  am_text_splice(text_obj, 2, 0, "X")
  am_commit(doc)

  patches <- am_diff(doc, before)
  expect_length(patches, 1)
  expect_equal(patches[[1]]$action, "splice")
  expect_equal(patches[[1]]$marks, list(bold = TRUE))
})

test_that("am_diff() materializes the empty-to-current transition", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_put(doc, AM_ROOT, "n", 42L)
  am_commit(doc)

  patches <- am_diff(doc, am_view_at(doc))
  actions <- vapply(patches, `[[`, character(1), "action")
  expect_true(all(actions == "put"))
  expect_true(any(vapply(
    patches,
    function(p) identical(p$path, list("key")) && identical(p$value, "value"),
    logical(1)
  )))
})

test_that("am_diff() moves backwards with reverting patches", {
  doc <- local_create()
  before <- am_view_point(doc)
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)
  after <- am_view_point(doc)

  patches <- am_diff(doc, after, before)
  expect_length(patches, 1)
  expect_equal(patches[[1]]$action, "delete")
  expect_equal(patches[[1]]$path, list("key"))
})

test_that("am_diff() rejects view points from other documents", {
  doc <- local_create()
  other <- local_create()

  expect_error(am_diff(doc, am_view_point(other)), "captured from `doc`")
  expect_error(am_diff(doc, doc), "am_view_point")
})

test_that("am_diff_incremental() falls back to a full diff then tracks", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  # Not tracking yet: first call diffs from the empty document
  first <- am_diff_incremental(doc)
  expect_true(length(first) > 0L)

  # Now tracking: nothing changed
  expect_equal(am_diff_incremental(doc), list())

  am_put(doc, AM_ROOT, "key2", 1L)
  am_commit(doc)
  patches <- am_diff_incremental(doc)
  expect_length(patches, 1)
  expect_equal(patches[[1]]$path, list("key2"))

  expect_equal(am_diff_incremental(doc), list())
})

test_that("am_update_diff_cursor() starts tracking without patches", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  am_update_diff_cursor(doc)
  expect_equal(am_diff_incremental(doc), list())

  # Uncommitted changes are visible to the incremental diff
  am_put(doc, AM_ROOT, "pending", TRUE)
  patches <- am_diff_incremental(doc)
  expect_length(patches, 1)
  expect_equal(patches[[1]]$path, list("pending"))
})

test_that("am_reset_diff_cursor() restores the full-diff fallback", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  am_update_diff_cursor(doc)
  am_reset_diff_cursor(doc)

  patches <- am_diff_incremental(doc)
  expect_true(length(patches) > 0L)
})

test_that("am_diff() between captured views yields visibility patches", {
  doc <- local_create()
  fork <- local_fork_author(doc, "alice")
  am_put(fork, AM_ROOT, "secret", "hidden")
  am_commit(fork)
  am_merge(doc, fork)

  before <- am_view_point(doc)
  am_author_mask(doc, "alice")
  after <- am_view_point(doc)

  # Same heads, but the write frontier changed
  expect_identical(am_view_heads(before), am_view_heads(after))

  patches <- am_diff(doc, before, after)
  expect_length(patches, 1)
  expect_equal(patches[[1]]$action, "delete")
  expect_equal(patches[[1]]$path, list("secret"))

  # Revealing restores the value
  am_author_reveal(doc, "alice")
  revealed <- am_diff(doc, after, am_view_point(doc))
  expect_length(revealed, 1)
  expect_equal(revealed[[1]]$action, "put")
  expect_equal(revealed[[1]]$path, list("secret"))
  expect_equal(revealed[[1]]$value, "hidden")

  # A view captured at bare heads is pinned to the frontier at capture time
  heads_view <- am_view_at(doc, am_view_heads(after))
  am_author_mask(doc, "alice")
  expect_equal(am_diff(doc, before, heads_view), list())

  masked_view <- am_view_at(doc, am_view_heads(after))
  expect_equal(am_diff(doc, before, masked_view), patches)
})

test_that("am_view_at() validates heads", {
  doc <- local_create()

  expect_error(am_view_at(doc, "not-heads"), "list of raw vectors")
  expect_error(am_view_at(doc, list("a")), "raw vectors")
})

test_that("am_view_heads() validates its input", {
  doc <- local_create()

  expect_error(am_view_heads(doc), "am_view_point")
  expect_error(am_view_heads("view"), "am_view_point")
})

test_that("view points print", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  expect_output(print(am_view_point(doc)), "<Automerge View Point>")
})
