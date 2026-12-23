# Fragment Tests (EXPERIMENTAL core API)

raw_to_hex <- function(x) {
  paste(format(x), collapse = "")
}

member_hashes <- function(fragments) {
  lapply(fragments, function(f) f$members) |>
    unlist(recursive = FALSE) |>
    vapply(raw_to_hex, character(1))
}

doc_hashes <- function(doc) {
  vapply(
    am_get_changes(doc),
    function(ch) raw_to_hex(am_change_hash(ch)),
    character(1)
  )
}

test_that("fragments cover an unattested document's history", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "a", 1)
  am_commit(doc)
  am_put(doc, AM_ROOT, "b", 2)
  am_commit(doc)
  am_put(doc, AM_ROOT, "c", 3)
  am_commit(doc)

  fragments <- am_fragments(doc)
  expect_type(fragments, "list")
  expect_gte(length(fragments), 1L)

  for (fragment in fragments) {
    expect_named(
      fragment,
      c("head", "level", "members", "boundary", "checkpoints")
    )
    expect_type(fragment$head, "raw")
    expect_length(fragment$head, 32L)
    expect_type(fragment$level, "integer")
    expect_gte(fragment$level, 0L)
    expect_true(raw_to_hex(fragment$head) %in% member_hashes(list(fragment)))
    for (hash_list in list(
      fragment$members,
      fragment$boundary,
      fragment$checkpoints
    )) {
      expect_type(hash_list, "list")
      for (hash in hash_list) {
        expect_type(hash, "raw")
        expect_length(hash, 32L)
      }
    }
  }

  # The fragments form a cover: every change is a member of exactly one
  expect_setequal(member_hashes(fragments), doc_hashes(doc))
  expect_length(
    member_hashes(fragments),
    length(unique(member_hashes(fragments)))
  )

  # An empty document has no fragments
  empty <- local_create()
  expect_equal(am_fragments(empty), list())
})

test_that("fragment level bounds filter and validate", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  all <- am_fragments(doc)
  expect_equal(am_fragments(doc, min_level = 0, max_level = Inf), all)

  for (fragment in am_fragments(doc, max_level = 0)) {
    expect_equal(fragment$level, 0L)
  }
  for (fragment in am_fragments(doc, min_level = 1)) {
    expect_gte(fragment$level, 1L)
  }

  expect_error(
    am_fragments(doc, min_level = 2, max_level = 1),
    "must not exceed"
  )
  expect_error(am_fragments(doc, min_level = -1), "non-negative integer")
  expect_error(am_fragments(doc, min_level = 0.5), "non-negative integer")
  expect_error(am_fragments(doc, min_level = NA), "non-negative integer")
})

test_that("fragments_since selects changes after the given heads", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "a", 1)
  am_commit(doc)
  heads <- am_get_heads(doc)

  am_put(doc, AM_ROOT, "b", 2)
  am_commit(doc)
  new_hash <- raw_to_hex(am_change_hash(am_get_last_local_change(doc)))

  # NULL heads covers the whole history
  expect_setequal(member_hashes(am_fragments_since(doc)), doc_hashes(doc))

  since <- am_fragments_since(doc, heads)
  expect_gte(length(since), 1L)
  # Coverage: every new change is a member of some returned fragment
  expect_true(new_hash %in% member_hashes(since))

  # Everything since current heads is empty
  expect_equal(am_fragments_since(doc, am_get_heads(doc)), list())

  # Level bounds apply here too
  expect_error(
    am_fragments_since(doc, heads, min_level = 2, max_level = 1),
    "must not exceed"
  )
})

test_that("am_get_fragment round-trips descriptors and handles misses", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  fragments <- am_fragments(doc)
  for (fragment in fragments) {
    expect_equal(am_get_fragment(doc, fragment$head), fragment)
  }

  expect_null(am_get_fragment(doc, as.raw(0:31)))
  expect_error(am_get_fragment(doc, raw(10)), "32 bytes")
  expect_error(am_get_fragment(doc, "hash"), "32 bytes")
})

test_that("bundled fragments transfer document history to a peer", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "title", "shopping")
  am_commit(doc)
  am_put(doc, AM_ROOT, "items", am_list())
  am_commit(doc)
  am_insert(doc, doc$items, 1, "milk")
  am_commit(doc)
  doc$count <- am_counter(0)
  am_counter_increment(doc, AM_ROOT, "count", 5)
  am_commit(doc)

  fragments <- am_fragments(doc)
  bytes <- am_bundle_fragments(doc, fragments)
  expect_type(bytes, "list")
  expect_length(bytes, length(fragments))
  for (raw_vec in bytes) {
    expect_type(raw_vec, "raw")
  }

  peer <- local_create()
  expect_identical(am_apply_fragments(peer, bytes), peer)
  expect_equal(peer$title, "shopping")
  expect_equal(peer$items[[1]], "milk")
  expect_equal(peer$count, 5)
  expect_equal(am_get_heads(peer), am_get_heads(doc))

  # Re-applying is a no-op, not an error
  am_apply_fragments(peer, bytes)
  expect_equal(am_get_heads(peer), am_get_heads(doc))

  # Raw head hashes are accepted in place of descriptors
  bytes_from_heads <- am_bundle_fragments(doc, lapply(fragments, `[[`, "head"))
  expect_equal(bytes_from_heads, bytes)
})

test_that("fragments_since drives incremental partial replication", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "a", 1)
  am_commit(doc)

  peer <- local_create()
  am_apply_fragments(peer, am_bundle_fragments(doc, am_fragments_since(doc)))
  expect_equal(peer$a, 1)

  am_put(doc, AM_ROOT, "b", 2)
  am_commit(doc)
  am_put(doc, AM_ROOT, "c", 3)
  am_commit(doc)

  # The doc knows only what the peer already has
  delta <- am_fragments_since(doc, am_get_heads(peer))
  expect_gte(length(delta), 1L)
  am_apply_fragments(peer, am_bundle_fragments(doc, delta))

  expect_equal(peer$b, 2)
  expect_equal(peer$c, 3)
  expect_equal(am_get_heads(peer), am_get_heads(doc))
})

test_that("bundle and apply validate their inputs", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  expect_error(
    am_bundle_fragments(doc, list(as.raw(0:31))),
    "No fragment with head"
  )
  expect_error(am_bundle_fragments(doc, "fragments"), "must be a list")
  expect_error(
    am_bundle_fragments(doc, list(list(head = "not raw"))),
    "fragment descriptors or raw head hashes"
  )
  expect_equal(am_bundle_fragments(doc, list()), list())

  expect_error(am_apply_fragments(doc, "bytes"), "list of raw vectors")
  expect_error(am_apply_fragments(doc, list("bytes")), "list of raw vectors")
  expect_error(am_apply_fragments(doc, list(charToRaw("garbage"))))
  expect_identical(am_apply_fragments(doc, list()), doc)
})

test_that("attested documents transfer published fragments only", {
  secret <- am_attestation_keygen()
  doc <- local_create_attested(am_attestation_author(secret))

  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  # Unpublished drafts are excluded from the cover
  draft_hash <- raw_to_hex(am_change_hash(am_get_last_local_change(doc)))
  expect_false(draft_hash %in% member_hashes(am_fragments(doc)))

  requests <- am_signing_requests(doc)
  sigs <- lapply(requests, function(req) {
    am_attestation_sign(req$message, secret)
  })
  am_signatures_insert(doc, lapply(requests, function(req) req$hash), sigs)

  fragments <- am_fragments(doc)
  expect_gte(length(fragments), 1L)
  expect_true(draft_hash %in% member_hashes(fragments))

  # A second attested document (different author) verifies and applies them
  peer <- local_create_attested(am_attestation_author(am_attestation_keygen()))
  bytes <- am_bundle_fragments(doc, fragments)
  am_apply_fragments(peer, bytes)
  expect_equal(peer$key, "value")

  # Fragments transfer only within the same attestation kind
  unattested <- local_create()
  expect_error(am_apply_fragments(unattested, bytes))

  plain <- local_create()
  am_put(plain, AM_ROOT, "key", "value")
  am_commit(plain)
  plain_bytes <- am_bundle_fragments(plain, am_fragments(plain))
  expect_error(am_apply_fragments(peer, plain_bytes))
})
