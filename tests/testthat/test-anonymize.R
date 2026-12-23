# Anonymization Tests

test_that("am_anonymize() returns a new document preserving structure", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "name", "alice")
  am_put(doc, AM_ROOT, "city", "london")
  am_put(doc, AM_ROOT, "notes", am_text("hello world"))
  am_commit(doc, "initial")

  anon <- local_anonymize(doc)

  expect_s3_class(anon, "am_doc")
  expect_equal(am_length(anon, AM_ROOT), 3L)
  expect_setequal(nchar(am_keys(anon, AM_ROOT)), c(4L, 5L, 5L))
})

test_that("am_anonymize() rewrites content but preserves lengths", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "name", "alice")
  am_put(doc, AM_ROOT, "notes", am_text("hello world"))
  am_commit(doc)

  anon <- local_anonymize(doc)

  expect_false("name" %in% am_keys(anon, AM_ROOT))
  expect_false("notes" %in% am_keys(anon, AM_ROOT))

  values <- lapply(am_keys(anon, AM_ROOT), function(key) {
    am_get(anon, AM_ROOT, key)
  })
  text <- Filter(function(x) inherits(x, "am_text"), values)
  strings <- Filter(is.character, values)

  expect_length(strings, 1L)
  expect_equal(nchar(strings[[1]]), 5L)
  expect_false(strings[[1]] == "alice")

  expect_length(text, 1L)
  content <- am_text_content(text[[1]])
  expect_equal(nchar(content), 11L)
  expect_false(content == "hello world")
  expect_equal(substr(content, 6, 6), " ")
})

test_that("am_anonymize() rewrites actor IDs, messages and change hashes", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc, "secret message")

  anon <- local_anonymize(doc)

  expect_false(identical(am_get_actor(anon), am_get_actor(doc)))
  expect_false(identical(am_get_heads(anon), am_get_heads(doc)))

  message <- am_change_message(am_get_changes(anon)[[1]])
  expect_equal(nchar(message), nchar("secret message"))
  expect_false(message == "secret message")
})

test_that("am_anonymize() with a seed is reproducible", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  seed <- as.raw(1:32)
  anon1 <- local_anonymize(doc, seed)
  anon2 <- local_anonymize(doc, seed)

  expect_identical(am_save(anon1), am_save(anon2))

  anon3 <- local_anonymize(doc, as.raw(32:1))
  expect_false(identical(am_save(anon1), am_save(anon3)))
})

test_that("am_anonymize() without a seed is not reproducible", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  anon1 <- local_anonymize(doc)
  anon2 <- local_anonymize(doc)

  expect_false(identical(am_save(anon1), am_save(anon2)))
})

test_that("am_anonymize() errors on invalid seed", {
  doc <- local_create()

  expect_error(am_anonymize(doc, as.raw(1:31)), "32-byte raw vector")
  expect_error(am_anonymize(doc, "abc"), "32-byte raw vector")
  expect_error(am_anonymize(doc, 42), "32-byte raw vector")
})

test_that("anonymized document saves and loads", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  anon <- local_anonymize(doc)
  loaded <- local_load(am_save(anon))

  expect_equal(am_length(loaded, AM_ROOT), 1L)
  expect_identical(am_keys(loaded, AM_ROOT), am_keys(anon, AM_ROOT))
})
