# Author Identity and Masking Tests

test_that("new documents have no author", {
  doc <- local_create()

  expect_null(am_author(doc))
  expect_equal(am_authors(doc), list())
})

test_that("am_fork_author() forks with an author identity", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  fork <- local_fork_author(doc, "alice")

  expect_s3_class(fork, "am_doc")
  expect_equal(am_author(fork), charToRaw("alice"))
  expect_false(identical(am_get_actor(fork), am_get_actor(doc)))
  expect_equal(fork$key, "value")

  # Document content and author are independent of the original
  expect_null(am_author(doc))
})

test_that("am_fork_author() accepts raw vector authors", {
  doc <- local_create()
  fork <- local_fork_author(doc, charToRaw("bob"))

  expect_equal(am_author(fork), charToRaw("bob"))
})

test_that("am_fork_author() errors on invalid authors", {
  doc <- local_create()

  expect_error(am_fork_author(doc, ""), "must not be empty")
  expect_error(am_fork_author(doc, raw(0)), "must not be empty")
  expect_error(am_fork_author(doc, 42), "character string or a raw vector")
})

test_that("author bindings propagate on merge", {
  doc <- local_create()
  fork <- local_fork_author(doc, "alice")
  am_put(fork, AM_ROOT, "from_alice", TRUE)
  am_commit(fork)
  am_merge(doc, fork)

  expect_equal(am_authors(doc), list(charToRaw("alice")))
  expect_equal(
    am_author_for_actor(doc, am_get_actor(fork)),
    charToRaw("alice")
  )
  expect_equal(
    am_actors_for_author(doc, "alice"),
    list(am_get_actor(fork))
  )
})

test_that("author queries work across synced documents", {
  doc1 <- local_create()
  fork <- local_fork_author(doc1, "alice")
  am_put(fork, AM_ROOT, "key", "value")
  am_commit(fork)

  doc2 <- local_create()
  sync12 <- am_sync_state()
  sync21 <- am_sync_state()
  repeat {
    msg1 <- am_sync_encode(fork, sync12)
    if (!is.null(msg1)) {
      am_sync_decode(doc2, sync21, msg1)
    }
    msg2 <- am_sync_encode(doc2, sync21)
    if (!is.null(msg2)) {
      am_sync_decode(fork, sync12, msg2)
    }
    if (is.null(msg1) && is.null(msg2)) break
  }

  expect_equal(am_authors(doc2), list(charToRaw("alice")))
  expect_equal(
    am_author_for_actor(doc2, am_get_actor(fork)),
    charToRaw("alice")
  )
})

test_that("am_author_for_actor() accepts hex string actor IDs", {
  doc <- local_create()
  fork <- local_fork_author(doc, "alice")
  am_put(fork, AM_ROOT, "key", "value")
  am_commit(fork)
  am_merge(doc, fork)

  expect_equal(
    am_author_for_actor(doc, am_get_actor_hex(fork)),
    charToRaw("alice")
  )
  expect_error(am_author_for_actor(doc, 42), "hex")
  expect_error(am_author_for_actor(doc, "zz"), "invalid actor ID")
})

test_that("author lookups return empty results for unknown identities", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  expect_null(am_author_for_actor(doc, am_get_actor(doc)))
  expect_equal(am_actors_for_author(doc, "nobody"), list())
})

test_that("am_author_hex() encodes authors as hex", {
  expect_equal(am_author_hex("alice"), "616c696365")
  expect_equal(am_author_hex(charToRaw("alice")), "616c696365")
  expect_error(am_author_hex(42), "character string or a raw vector")
})

test_that("masking hides an author's changes and reveal restores them", {
  doc <- local_create()
  fork <- local_fork_author(doc, "alice")
  am_put(fork, AM_ROOT, "secret", "hidden")
  am_commit(fork)
  am_merge(doc, fork)

  expect_equal(doc$secret, "hidden")
  expect_false(am_author_is_masked(doc, "alice"))

  am_author_mask(doc, "alice")
  expect_true(am_author_is_masked(doc, "alice"))
  expect_null(doc$secret)

  am_author_reveal(doc, "alice")
  expect_false(am_author_is_masked(doc, "alice"))
  expect_equal(doc$secret, "hidden")
})

test_that("masking with heads hides only later changes", {
  doc <- local_create()
  fork <- local_fork_author(doc, "alice")
  am_put(fork, AM_ROOT, "first", 1L)
  am_commit(fork)
  am_merge(doc, fork)

  heads <- am_get_heads(doc)
  am_author_mask(doc, "alice", heads)

  expect_true(am_author_is_masked(doc, "alice"))
  expect_equal(doc$first, 1)

  am_put(fork, AM_ROOT, "second", 2L)
  am_commit(fork)
  am_merge(doc, fork)

  expect_equal(doc$first, 1)
  expect_null(doc$second)

  am_author_reveal(doc, "alice")
  expect_equal(doc$second, 2)
})

test_that("masking an unknown author is allowed", {
  doc <- local_create()

  expect_no_error(am_author_mask(doc, "nobody"))
  expect_true(am_author_is_masked(doc, "nobody"))
  expect_no_error(am_author_reveal(doc, "nobody"))
  expect_false(am_author_is_masked(doc, "nobody"))
})

test_that("am_author_mask() and am_author_reveal() return invisibly", {
  doc <- local_create()

  expect_invisible(am_author_mask(doc, "alice"))
  expect_invisible(am_author_reveal(doc, "alice"))
})

test_that("unattested documents report graceful publication state", {
  doc <- local_create()

  expect_false(am_has_unpublished_changes(doc))
  expect_equal(am_published_heads(doc), list())

  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  expect_false(am_has_unpublished_changes(doc))
  expect_equal(am_published_heads(doc), am_get_heads(doc))
})

test_that("am_published_heads() commits pending operations first", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")

  heads <- am_published_heads(doc)

  expect_equal(am_pending_ops(doc), 0L)
  expect_equal(heads, am_get_heads(doc))
})
