# Capture the current view point of a document

A view point identifies a position from which a document is read: its
current heads together with the write frontier pinned at capture time.
Because the frontier is pinned, a captured view point keeps describing
the same view after a later
[`am_author_mask()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_mask.md)
or
[`am_author_reveal()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_reveal.md),
so
[`am_diff()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff.md)
between two captured view points yields exactly the visibility change
between them.

## Usage

``` r
am_view_point(doc)
```

## Arguments

- doc:

  An Automerge document

## Value

An `am_view_point` object (external pointer) for use with
[`am_diff()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff.md)
and
[`am_view_heads()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_heads.md).

## See also

[`am_view_at()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_at.md),
[`am_diff()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff.md),
[`am_view_heads()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_heads.md)

## Examples

``` r
doc <- am_create()
am_put(doc, AM_ROOT, "key", "value")
am_commit(doc)

view <- am_view_point(doc)
am_view_heads(view)
#> [[1]]
#>  [1] 5c 59 36 86 e9 9d 03 7c 0c ad bc 4d 43 a0 40 6e 37 86 95 a8 da 6f
#> [23] 44 e4 4e 67 6f 95 a5 cb aa 63
#> 

am_close(doc)
```
