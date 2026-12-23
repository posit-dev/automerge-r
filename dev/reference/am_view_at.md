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
#>  [1] c3 4c 1a a7 e3 6b e2 c1 cc 2e e2 0c b6 1b 2d 71 1b 8f 93 07 e1 88
#> [23] ec c5 e1 c4 62 aa de 36 4c a3
#> 

am_close(doc)
```
