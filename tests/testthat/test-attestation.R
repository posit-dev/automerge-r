# Attestation and Signature Tests

hex_to_raw <- function(x) {
  as.raw(strtoi(substring(x, seq(1, nchar(x), 2), seq(2, nchar(x), 2)), 16L))
}

test_that("keygen produces random 32-byte secrets with derivable authors", {
  secret <- am_attestation_keygen()
  expect_type(secret, "raw")
  expect_length(secret, 32L)

  author <- am_attestation_author(secret)
  expect_type(author, "raw")
  expect_length(author, 32L)

  expect_equal(am_attestation_author(secret), author)
  expect_false(identical(am_attestation_keygen(), secret))
})

test_that("attestation helpers match RFC 8032 test vectors", {
  # RFC 8032 TEST 1 (empty message)
  secret1 <- hex_to_raw(
    "9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60"
  )
  public1 <- hex_to_raw(
    "d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a"
  )
  sig1 <- hex_to_raw(paste0(
    "e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e06522490155",
    "5fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b"
  ))
  expect_equal(am_attestation_author(secret1), public1)
  expect_equal(am_attestation_sign(raw(0), secret1), sig1)

  # RFC 8032 TEST 2 (1-byte message)
  secret2 <- hex_to_raw(
    "4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb"
  )
  public2 <- hex_to_raw(
    "3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c"
  )
  sig2 <- hex_to_raw(paste0(
    "92a009a9f0d4cab8720e820b5f642540a2b27b5416503f8fb3762223ebdb69da",
    "085ac1e43e15996e458f3613d0f11d8c387b2eaeb4302aeeb00d291612bb0c00"
  ))
  expect_equal(am_attestation_author(secret2), public2)
  expect_equal(am_attestation_sign(as.raw(0x72), secret2), sig2)
})

test_that("verify accepts a signature from an external signer", {
  # Produced with OpenSSL over signing_message(as.raw(0:31)) using the
  # RFC 8032 TEST 1 key, independently of automerge's ed25519 implementation.
  author <- hex_to_raw(
    "d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a"
  )
  sig <- hex_to_raw(paste0(
    "745c6eb20df0297b0c6b95351926ff99d172a8d361a074e53b5ca0637f2452b302",
    "6dccf00710fcde9ef941ba6d1d8674592a65cd3f9ffc7c3b4680f757ca5400"
  ))
  expect_true(am_attestation_verify(author, as.raw(0:31), sig))

  tampered <- sig
  tampered[1] <- xor(tampered[1], as.raw(1))
  expect_false(am_attestation_verify(author, as.raw(0:31), tampered))
})

test_that("attestation helpers validate their inputs", {
  expect_error(am_attestation_author(raw(31)), "raw vector of 32 bytes")
  expect_error(am_attestation_author("secret"), "raw vector of 32 bytes")
  expect_error(am_attestation_sign(raw(0), raw(31)), "raw vector of 32 bytes")
  expect_error(am_attestation_sign("message", raw(32)), "raw vector")
  expect_error(am_doc_create_attested(raw(16)), "raw vector of 32 bytes")
  expect_error(am_load_attested(raw(0), raw(16)), "raw vector of 32 bytes")
  expect_error(
    am_attestation_verify(raw(32), raw(32), raw(63)),
    "raw vector of 64 bytes"
  )
  expect_error(am_load_attested("data", raw(32)), "raw vector")
})

test_that("attested documents sign and publish changes end to end", {
  secret <- am_attestation_keygen()
  author <- am_attestation_author(secret)
  doc <- local_create_attested(author)

  expect_equal(am_author(doc), author)
  expect_false(am_has_unpublished_changes(doc))

  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  expect_true(am_has_unpublished_changes(doc))

  requests <- am_signing_requests(doc)
  expect_length(requests, 1L)
  expect_length(requests[[1]]$hash, 32L)
  expect_length(requests[[1]]$message, 61L)
  expect_equal(
    rawToChar(requests[[1]]$message[1:29]),
    "automerge-change-signature-v1"
  )
  expect_equal(requests[[1]]$message[30:61], requests[[1]]$hash)
  expect_equal(
    requests[[1]]$hash,
    am_change_hash(am_get_last_local_change(doc))
  )

  sig <- am_attestation_sign(requests[[1]]$message, secret)
  expect_length(sig, 64L)
  expect_true(am_attestation_verify(author, requests[[1]]$hash, sig))

  tampered <- sig
  tampered[1] <- xor(tampered[1], as.raw(1))
  expect_false(am_attestation_verify(author, requests[[1]]$hash, tampered))

  outcomes <- am_signatures_insert(doc, list(requests[[1]]$hash), list(sig))
  expect_length(outcomes, 1L)
  expect_equal(outcomes[[1]]$hash, requests[[1]]$hash)
  expect_equal(outcomes[[1]]$status, "stored")
  expect_null(outcomes[[1]]$error)

  expect_false(am_has_unpublished_changes(doc))
  expect_equal(am_published_heads(doc), am_get_heads(doc))
  expect_length(am_signing_requests(doc), 0L)
})

test_that("re-inserting a signature reports a duplicate", {
  secret <- am_attestation_keygen()
  doc <- local_create_attested(am_attestation_author(secret))
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  req <- am_signing_requests(doc)[[1]]
  sig <- am_attestation_sign(req$message, secret)
  am_signatures_insert(doc, list(req$hash), list(sig))

  outcome <- am_signatures_insert(doc, list(req$hash), list(sig))[[1]]
  expect_equal(outcome$status, "duplicate")
  expect_null(outcome$error)
})

test_that("invalid signatures fail per entry without stopping the batch", {
  secret <- am_attestation_keygen()
  doc <- local_create_attested(am_attestation_author(secret))
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  requests <- am_signing_requests(doc)
  hash <- requests[[1]]$hash

  # Signed by the wrong key
  wrong_sig <- am_attestation_sign(
    requests[[1]]$message,
    am_attestation_keygen()
  )
  # Unknown change hash
  unknown_hash <- as.raw(0:31)
  good_sig <- am_attestation_sign(requests[[1]]$message, secret)

  hashes <- list(hash, unknown_hash, hash)
  sigs <- list(wrong_sig, good_sig, good_sig)

  outcomes <- am_signatures_insert(doc, hashes, sigs)
  expect_length(outcomes, 3L)

  expect_equal(outcomes[[1]]$status, "failed")
  expect_match(outcomes[[1]]$error, "verification failed")
  expect_equal(outcomes[[2]]$status, "failed")
  expect_match(outcomes[[2]]$error, "not applied")
  expect_equal(outcomes[[3]]$status, "stored")

  # The valid entry still published the change
  expect_false(am_has_unpublished_changes(doc))
})

test_that("signature operations raise classed errors on unattested docs", {
  doc <- local_create()
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  err <- expect_error(am_signing_requests(doc), class = "am_error_not_attested")
  expect_match(conditionMessage(err), "attested")

  expect_error(
    am_signatures_insert(doc, list(as.raw(0:31)), list(raw(64))),
    class = "am_error_not_attested"
  )
})

test_that("am_signatures_insert validates its inputs", {
  secret <- am_attestation_keygen()
  doc <- local_create_attested(am_attestation_author(secret))

  expect_error(
    am_signatures_insert(doc, list(as.raw(0:31)), list(raw(64), raw(64))),
    "same length"
  )
  expect_error(
    am_signatures_insert(doc, list(as.raw(0:31)), list(raw(63))),
    "raw vector of 64 bytes"
  )
  expect_error(
    am_signatures_insert(doc, as.raw(0:31), list(raw(64))),
    "list of raw vectors"
  )
  expect_error(
    am_signatures_insert(doc, list(as.raw(0:31)), raw(64)),
    "list of raw vectors"
  )

  expect_equal(am_signatures_insert(doc, list(), list()), list())
})

test_that("multiple unpublished changes produce one signing request each", {
  secret <- am_attestation_keygen()
  doc <- local_create_attested(am_attestation_author(secret))

  am_put(doc, AM_ROOT, "a", 1)
  am_commit(doc)
  am_put(doc, AM_ROOT, "b", 2)
  am_commit(doc)

  requests <- am_signing_requests(doc)
  expect_length(requests, 2L)
  expect_false(identical(requests[[1]]$hash, requests[[2]]$hash))

  sigs <- lapply(requests, function(req) {
    am_attestation_sign(req$message, secret)
  })
  outcomes <- am_signatures_insert(
    doc,
    lapply(requests, function(req) req$hash),
    sigs
  )
  expect_equal(
    vapply(outcomes, `[[`, character(1), "status"),
    c("stored", "stored")
  )
  expect_false(am_has_unpublished_changes(doc))
})

test_that("attested documents round-trip through attested save and load", {
  secret <- am_attestation_keygen()
  author <- am_attestation_author(secret)
  doc <- local_create_attested(author)
  am_put(doc, AM_ROOT, "key", "value")
  am_commit(doc)

  requests <- am_signing_requests(doc)
  sigs <- lapply(requests, function(req) {
    am_attestation_sign(req$message, secret)
  })
  am_signatures_insert(doc, lapply(requests, function(req) req$hash), sigs)

  loaded <- local_load_attested(am_save(doc), author)
  expect_equal(loaded$key, "value")
  expect_equal(am_author(loaded), author)
  expect_false(am_has_unpublished_changes(loaded))
  expect_equal(am_published_heads(loaded), am_get_heads(loaded))

  # Signed content is rejected by an unattested load
  expect_error(am_load(am_save(doc)))
})

test_that("sync is rejected for attested documents", {
  secret <- am_attestation_keygen()
  doc <- local_create_attested(am_attestation_author(secret))
  expect_error(am_sync_encode(doc, am_sync_state()), "sync protocol")
})

test_that("merge requires matching attestation modes", {
  doc1 <- local_create_attested(am_attestation_author(am_attestation_keygen()))
  doc2 <- local_create()
  expect_error(am_merge(doc2, doc1), "attested")
  expect_error(am_merge(doc1, doc2), "attested")
})

test_that("attested documents merge published history with other attested documents", {
  secret1 <- am_attestation_keygen()
  secret2 <- am_attestation_keygen()
  doc1 <- local_create_attested(am_attestation_author(secret1))
  doc2 <- local_create_attested(am_attestation_author(secret2))

  am_put(doc1, AM_ROOT, "key", "value")
  am_commit(doc1)

  # Unpublished drafts do not transfer
  am_merge(doc2, doc1)
  expect_null(doc2$key)

  requests <- am_signing_requests(doc1)
  sigs <- lapply(requests, function(req) {
    am_attestation_sign(req$message, secret1)
  })
  am_signatures_insert(doc1, lapply(requests, function(req) req$hash), sigs)

  am_merge(doc2, doc1)
  expect_equal(doc2$key, "value")
  expect_equal(
    am_author_for_actor(doc2, am_get_actor(doc1)),
    am_author(doc1)
  )
})
