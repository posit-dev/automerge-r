# Get the heads of a view point

Returns the change hashes identifying the document state a view point
reads from. Two view points can share the same heads yet differ in
visibility (see
[`am_view_point()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_point.md)),
so equal heads do not imply an empty
[`am_diff()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff.md).

## Usage

``` r
am_view_heads(view)
```

## Arguments

- view:

  An `am_view_point` object from
  [`am_view_point()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_point.md)
  or
  [`am_view_at()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_at.md).

## Value

A list of raw vectors (change hashes), or an empty list for the view of
the empty document.

## See also

[`am_view_point()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_point.md),
[`am_get_heads()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_heads.md)

## Examples

``` r
doc <- am_create()
am_put(doc, AM_ROOT, "key", "value")
am_commit(doc)

view <- am_view_point(doc)
identical(am_view_heads(view), am_get_heads(doc))  # TRUE
#> [1] TRUE

am_close(doc)
```
