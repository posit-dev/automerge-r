# Start tracking view changes without returning patches

Sets the document's diff cursor to its current view point, discards any
accumulated patches, and begins recording subsequent view changes for
[`am_diff_incremental()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff_incremental.md).

## Usage

``` r
am_update_diff_cursor(doc)
```

## Arguments

- doc:

  An Automerge document

## Value

The document `doc` (invisibly).

## See also

[`am_diff_incremental()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff_incremental.md),
[`am_reset_diff_cursor()`](https://posit-dev.github.io/automerge-r/dev/reference/am_reset_diff_cursor.md)

## Examples

``` r
doc <- am_create()
am_put(doc, AM_ROOT, "key", "value")
am_commit(doc)

am_update_diff_cursor(doc)
am_diff_incremental(doc)  # empty list: tracking started just now
#> list()

am_close(doc)
```
