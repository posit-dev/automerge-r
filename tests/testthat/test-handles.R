test_that("am_close rejects non-document handles", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)
  change <- am_get_last_local_change(doc)
  hash <- am_change_hash(change)

  expect_error(am_close(change), "Expected external pointer for document")
  expect_identical(am_change_hash(change), hash)

  sync_state <- am_sync_state()
  expect_error(am_close(sync_state), "Expected external pointer for document")
  expect_type(am_sync_state_encode(sync_state), "raw")
})

test_that("native APIs reject mismatched handle types", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "text", am_text("hello"))
  text <- am_get(doc, AM_ROOT, "text")
  cursor <- am_cursor(text, 0)
  sync_state <- am_sync_state()
  view <- am_view_point(doc)

  expect_error(am_save(sync_state), "Expected external pointer for document")
  expect_error(
    am_sync_state_encode(doc),
    "Expected external pointer for sync state"
  )
  expect_error(
    am_get(doc, doc, "text"),
    "Expected external pointer for object ID"
  )
  expect_error(am_text_content(doc), "Expected external pointer for am_object")
  expect_error(am_change_hash(doc), "change must be an am_change object")
  expect_error(am_cursor_to_bytes(doc), "cursor must be an am_cursor object")
  expect_error(
    am_cursor_equal(cursor, doc),
    "cursor2 must be an am_cursor object"
  )
  expect_error(am_view_heads(doc), "view must be an am_view_point object")
  expect_error(
    am_cursor_from_bytes(am_cursor_to_bytes(cursor), doc),
    "obj must be a text object"
  )

  spoofed <- doc
  class(spoofed) <- c("am_cursor", class(spoofed))
  expect_error(
    am_cursor_to_bytes(spoofed),
    "cursor must be an am_cursor object"
  )

  expect_equal(am_cursor_position(cursor), 0)
  expect_equal(am_text_content(text), "hello")
  expect_identical(am_view_heads(view), am_get_heads(doc))
})
