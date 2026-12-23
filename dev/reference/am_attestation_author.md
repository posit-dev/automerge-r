# Derive the author identity of an attestation secret key

Derives the Ed25519 public key of a secret key. The public key is the
author identity under which an attested document commits and against
which its signatures are verified.

## Usage

``` r
am_attestation_author(secret)
```

## Arguments

- secret:

  Raw vector of 32 bytes, as returned by
  [`am_attestation_keygen()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_keygen.md).

## Value

A raw vector of 32 bytes (the Ed25519 public key).

## See also

[`am_attestation_keygen()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_keygen.md),
[`am_doc_create_attested()`](https://posit-dev.github.io/automerge-r/dev/reference/am_doc_create_attested.md)

## Examples

``` r
secret <- am_attestation_keygen()
author <- am_attestation_author(secret)
identical(am_attestation_author(secret), author)  # TRUE: deterministic
#> [1] TRUE
```
