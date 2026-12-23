# Create a new attested document

Creates a document with a fixed attested author: an Ed25519 public key
under which all local changes are signed before they are published.
Committed changes remain unpublished drafts until a valid signature made
with the corresponding secret key is inserted with
[`am_signatures_insert()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signatures_insert.md).

## Usage

``` r
am_doc_create_attested(author)
```

## Arguments

- author:

  Raw vector of 32 bytes: the Ed25519 public key, as returned by
  [`am_attestation_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_author.md).

## Value

An external pointer to the Automerge document with class
`c("am_doc", "automerge")`.

## Details

Attested documents do not support the sync protocol
([`am_sync()`](https://posit-dev.github.io/automerge-r/dev/reference/am_sync.md)
et al.); transfer their history with
[`am_save()`](https://posit-dev.github.io/automerge-r/dev/reference/am_save.md)
/
[`am_load_attested()`](https://posit-dev.github.io/automerge-r/dev/reference/am_load_attested.md)
or by merging with another attested document via
[`am_merge()`](https://posit-dev.github.io/automerge-r/dev/reference/am_merge.md)
instead.

## See also

[`am_load_attested()`](https://posit-dev.github.io/automerge-r/dev/reference/am_load_attested.md),
[`am_signing_requests()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signing_requests.md),
[`am_signatures_insert()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signatures_insert.md),
[`am_attestation_keygen()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_keygen.md)

## Examples

``` r
secret <- am_attestation_keygen()
author <- am_attestation_author(secret)
doc <- am_doc_create_attested(author)

am_put(doc, AM_ROOT, "key", "value")
am_commit(doc)
am_signing_requests(doc)
#> [[1]]
#> [[1]]$hash
#>  [1] 67 8b 3a 3e c1 12 9c 34 ab 3b 37 0b 0d 9e 14 b1 70 46 8c f8 94 58
#> [23] 1a 7a 25 f6 2e 6e 92 d5 fd 17
#> 
#> [[1]]$message
#>  [1] 61 75 74 6f 6d 65 72 67 65 2d 63 68 61 6e 67 65 2d 73 69 67 6e 61
#> [23] 74 75 72 65 2d 76 31 67 8b 3a 3e c1 12 9c 34 ab 3b 37 0b 0d 9e 14
#> [45] b1 70 46 8c f8 94 58 1a 7a 25 f6 2e 6e 92 d5 fd 17
#> 
#> 

am_close(doc)
```
