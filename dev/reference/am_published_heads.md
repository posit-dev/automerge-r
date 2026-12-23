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
#>  [1] c5 c8 d5 5a 3d 45 47 95 68 b9 c1 74 f1 3d 85 6c c6 39 4b e5 33 ae
#> [23] 8d a2 a8 ca 9d ee 84 49 c4 d7
#> 

am_close(doc)
```
