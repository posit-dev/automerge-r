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
#>  [1] 0a c6 b1 e9 e5 46 21 85 18 a0 ae 3e 5f 64 05 60 98 d7 74 f8 9a 5b
#> [23] f6 99 3d 26 b2 1e ed 34 da 1a
#> 

am_close(doc)
```
