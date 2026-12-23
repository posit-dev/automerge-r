# Load an attested document from binary format

Deserializes a document as an attested document with the given author.
Use this instead of
[`am_load()`](https://posit-dev.github.io/automerge-r/dev/reference/am_load.md)
for documents saved by an attested document: their saved content carries
signature proofs that
[`am_load()`](https://posit-dev.github.io/automerge-r/dev/reference/am_load.md)
rejects.

## Usage

``` r
am_load_attested(data, author)
```

## Arguments

- data:

  A raw vector containing a serialized Automerge document.

- author:

  Raw vector of 32 bytes: the Ed25519 public key, as returned by
  [`am_attestation_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_author.md).

## Value

An external pointer to the Automerge document with class
`c("am_doc", "automerge")`.

## See also

[`am_doc_create_attested()`](https://posit-dev.github.io/automerge-r/dev/reference/am_doc_create_attested.md),
[`am_load()`](https://posit-dev.github.io/automerge-r/dev/reference/am_load.md)

## Examples

``` r
secret <- am_attestation_keygen()
author <- am_attestation_author(secret)
doc <- am_doc_create_attested(author)

bytes <- am_save(doc)
loaded <- am_load_attested(bytes, author)

am_close(doc)
am_close(loaded)
```
