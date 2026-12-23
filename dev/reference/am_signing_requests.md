# Get the signing requests of an attested document

Returns the locally committed changes awaiting a signature from the
document's attested author, each with the exact domain-separated message
to sign. Sign `message` with the author's secret key
([`am_attestation_sign()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_sign.md)
or any Ed25519 signer) and insert the result with
[`am_signatures_insert()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signatures_insert.md)
to publish the change.

## Usage

``` r
am_signing_requests(doc)
```

## Arguments

- doc:

  An Automerge document

## Value

A list of signing requests. Each request is a named list with elements:

- `hash`:

  Raw vector of 32 bytes: the change hash.

- `message`:

  Raw vector of 61 bytes: the domain-separated message to sign (the
  ASCII prefix `automerge-change-signature-v1` followed by the raw
  hash).

An empty list when no signatures are currently requested; note this does
not imply all changes are published (see
[`am_has_unpublished_changes()`](https://posit-dev.github.io/automerge-r/dev/reference/am_has_unpublished_changes.md)).

## Errors

Raises an error of class `"am_error_not_attested"` if `doc` is not an
attested document.

## See also

[`am_signatures_insert()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signatures_insert.md),
[`am_doc_create_attested()`](https://posit-dev.github.io/automerge-r/dev/reference/am_doc_create_attested.md)

## Examples

``` r
secret <- am_attestation_keygen()
doc <- am_doc_create_attested(am_attestation_author(secret))

am_put(doc, AM_ROOT, "key", "value")
am_commit(doc)

requests <- am_signing_requests(doc)
sigs <- lapply(requests, function(req) am_attestation_sign(req$message, secret))
am_signatures_insert(doc, lapply(requests, function(req) req$hash), sigs)
#> [[1]]
#> [[1]]$hash
#>  [1] f8 d6 c9 3d 8f a2 67 0e 06 13 fa 03 3b d6 ec a7 f9 cb d8 39 6c ff
#> [23] 26 f6 7d 33 85 13 13 36 d8 aa
#> 
#> [[1]]$status
#> [1] "stored"
#> 
#> [[1]]$error
#> NULL
#> 
#> 

am_close(doc)
```
