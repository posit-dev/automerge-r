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
#>  [1] 17 fd b9 15 c9 21 5f 88 24 84 a5 33 81 a4 0a 86 0c 5d 61 06 0b 69
#> [23] 3a 38 e1 b5 c8 2c ad e1 0d 4f
#> 

am_close(doc)
```
