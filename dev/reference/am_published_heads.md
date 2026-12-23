# Get the published heads of a document

Returns the published heads of a document, committing any pending
operations first. In an unattested document these are the document's
current heads.

## Usage

``` r
am_published_heads(doc)
```

## Arguments

- doc:

  An Automerge document

## Value

A list of raw vectors (change hashes), or an empty list if the document
has no changes.

## See also

[`am_get_heads()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_heads.md),
[`am_has_unpublished_changes()`](https://posit-dev.github.io/automerge-r/dev/reference/am_has_unpublished_changes.md)

## Examples

``` r
doc <- am_create()
am_put(doc, AM_ROOT, "key", "value")
am_commit(doc)

am_published_heads(doc)
#> [[1]]
#>  [1] 77 08 b9 6a 6a b0 d8 75 c6 87 16 33 77 29 88 91 be 31 19 4e e0 3f
#> [23] 87 a0 75 97 80 c5 58 d5 23 8e
#> 

am_close(doc)
```
