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
#>  [1] e3 df 0c 68 87 8c 09 5a 1e 46 cf a8 67 1c c2 91 c4 22 01 44 d8 78
#> [23] e8 1f d7 c4 3c 78 59 99 c1 70
#> 

am_close(doc)
```
