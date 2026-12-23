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
#>  [1] b5 fb d3 a7 51 7f 62 53 2a ea aa 6d cc 27 c5 b3 69 28 2b 05 b4 bd
#> [23] 8e e4 29 97 d3 85 83 84 19 6f
#> 

am_close(doc)
```
