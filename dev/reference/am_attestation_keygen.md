# Generate an Ed25519 secret key for attestation

Generates a random 32-byte secret key. The matching public key, derived
with
[`am_attestation_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_author.md),
is the author identity of an attested document (see
[`am_doc_create_attested()`](https://posit-dev.github.io/automerge-r/dev/reference/am_doc_create_attested.md)).

## Usage

``` r
am_attestation_keygen()
```

## Value

A raw vector of 32 bytes (the secret key). Keep it secret: anyone
holding it can sign changes as the corresponding author.

## See also

[`am_attestation_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_author.md),
[`am_attestation_sign()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_sign.md),
[`am_doc_create_attested()`](https://posit-dev.github.io/automerge-r/dev/reference/am_doc_create_attested.md)

## Examples

``` r
secret <- am_attestation_keygen()
author <- am_attestation_author(secret)
length(secret)  # 32
#> [1] 32
length(author)  # 32
#> [1] 32
```
