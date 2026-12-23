# Verify a signature over a change hash

Verifies an Ed25519 signature over the domain-separated signing message
of a change hash: the same bytes
[`am_signing_requests()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signing_requests.md)
returns as `message`. Verification checks only the key, hash and
signature; it does not validate a change's contents or its
actor-to-author binding.

## Usage

``` r
am_attestation_verify(author, hash, signature)
```

## Arguments

- author:

  Raw vector of 32 bytes: the Ed25519 public key, as returned by
  [`am_attestation_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_author.md).

- hash:

  Raw vector of 32 bytes (a change hash).

- signature:

  Raw vector of 64 bytes (an Ed25519 signature).

## Value

`TRUE` if the signature is valid for `hash` under `author`, `FALSE`
otherwise.

## See also

[`am_attestation_sign()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_sign.md),
[`am_signing_requests()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signing_requests.md)

## Examples

``` r
secret <- am_attestation_keygen()
author <- am_attestation_author(secret)
doc <- am_doc_create_attested(author)
am_put(doc, AM_ROOT, "key", "value")
am_commit(doc)

req <- am_signing_requests(doc)[[1]]
sig <- am_attestation_sign(req$message, secret)
am_attestation_verify(author, req$hash, sig)  # TRUE
#> [1] TRUE

am_close(doc)
```
