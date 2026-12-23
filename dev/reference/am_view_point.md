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
#>  [1] 77 ae 85 82 b5 03 8e 05 9a 3d b1 69 1c 96 61 8c a4 6f b8 54 47 19
#> [23] ea 13 b6 b1 72 67 f7 ff 17 0c
#> 

am_close(doc)
```
