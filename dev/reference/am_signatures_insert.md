# Insert signatures into a document

Verifies externally produced Ed25519 signatures against the recorded
author of each targeted change and inserts the valid ones, then
publishes all local history proven by the new evidence. Each signature
is processed independently: individual failures are reported per entry
and never stop later entries.

## Usage

``` r
am_signatures_insert(doc, hashes, signatures)
```

## Arguments

- doc:

  An Automerge document

- hashes:

  A list of raw vectors (change hashes), as found in the results of
  [`am_signing_requests()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signing_requests.md).

- signatures:

  A list of raw vectors of 64 bytes (Ed25519 signatures), positionally
  matched to `hashes`.

## Value

A list of outcomes, one per input pair. Each outcome is a named list
with elements:

- `hash`:

  Raw vector of 32 bytes: the targeted change hash.

- `status`:

  `"stored"` (new evidence retained), `"duplicate"` (already retained),
  `"dropped_overflow"` (evidence budget full) or `"failed"`.

- `error`:

  The failure message when `status` is `"failed"`, or `NULL`.

## Errors

Raises an error of class `"am_error_not_attested"` if `doc` is not an
attested document.

## See also

[`am_signing_requests()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signing_requests.md),
[`am_attestation_sign()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_sign.md),
[`am_published_heads()`](https://posit-dev.github.io/automerge-r/dev/reference/am_published_heads.md)

## Examples

``` r
secret <- am_attestation_keygen()
doc <- am_doc_create_attested(am_attestation_author(secret))

am_put(doc, AM_ROOT, "key", "value")
am_commit(doc)
am_has_unpublished_changes(doc)  # TRUE: draft awaits a signature
#> [1] TRUE

requests <- am_signing_requests(doc)
sigs <- lapply(requests, function(req) am_attestation_sign(req$message, secret))
outcomes <- am_signatures_insert(doc, lapply(requests, function(req) req$hash), sigs)
outcomes[[1]]$status  # "stored"
#> [1] "stored"

am_has_unpublished_changes(doc)  # FALSE: published
#> [1] FALSE
am_published_heads(doc)
#> [[1]]
#>  [1] b6 4d ae d1 95 27 77 a2 16 6d 64 f7 d4 9a 30 fa 08 16 46 52 e7 77
#> [23] 0f c7 23 a3 fe b1 a7 f8 40 a5
#> 

am_close(doc)
```
