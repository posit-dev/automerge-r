# Sign a message with an attestation secret key

Produces an Ed25519 signature over arbitrary message bytes, typically
the `message` element of a signing request from
[`am_signing_requests()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signing_requests.md).
A convenience for keeping the whole attestation flow in R; signatures
produced by any external Ed25519 signer are accepted by
[`am_signatures_insert()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signatures_insert.md)
and
[`am_attestation_verify()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_verify.md)
equally.

## Usage

``` r
am_attestation_sign(message, secret)
```

## Arguments

- message:

  Raw vector (message bytes).

- secret:

  Raw vector of 32 bytes, as returned by
  [`am_attestation_keygen()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_keygen.md).

## Value

A raw vector of 64 bytes (the Ed25519 signature).

## See also

[`am_attestation_verify()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_verify.md),
[`am_signing_requests()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signing_requests.md),
[`am_signatures_insert()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signatures_insert.md)

## Examples

``` r
secret <- am_attestation_keygen()
sig <- am_attestation_sign(charToRaw("hello"), secret)
length(sig)  # 64
#> [1] 64
```
