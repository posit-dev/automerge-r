# Capture the view point of a document at the given heads

Creates a view point at `heads`, with the write frontier pinned at
capture time: like a view point from
[`am_view_point()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_point.md),
it keeps describing the same view after a later
[`am_author_mask()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_mask.md)
or
[`am_author_reveal()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_reveal.md).
With `heads = NULL` the view is that of the empty document, which makes
`am_diff(doc, am_view_at(doc))` a materialization of the current state
as patches.

## Usage

``` r
am_view_at(doc, heads = NULL)
```

## Arguments

- doc:

  An Automerge document

- heads:

  `NULL` (default) for the view of the empty document, or a list of raw
  vectors (change hashes) as returned by
  [`am_get_heads()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_heads.md).

## Value

An `am_view_point` object (external pointer) for use with
[`am_diff()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff.md)
and
[`am_view_heads()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_heads.md).

## See also

[`am_view_point()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_point.md),
[`am_diff()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff.md),
[`am_get_heads()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_heads.md)

## Examples

``` r
doc <- am_create()
am_put(doc, AM_ROOT, "key", "value")
am_commit(doc)
heads <- am_get_heads(doc)
am_put(doc, AM_ROOT, "key", "updated")
am_commit(doc)

# View at the historical heads
view <- am_view_at(doc, heads)
am_view_heads(view)
#> [[1]]
#>  [1] c9 21 f4 30 c0 87 ca e9 e3 36 89 fe 9b d3 e6 54 09 cf e2 30 d1 e9
#> [23] 0b 15 b8 2c a3 3f 21 33 7d 67
#> 

am_close(doc)
```
