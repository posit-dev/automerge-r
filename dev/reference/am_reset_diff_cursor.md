# Stop tracking view changes

Erases the document's diff cursor and stops recording patches for
[`am_diff_incremental()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff_incremental.md).
The next call to
[`am_diff_incremental()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff_incremental.md)
falls back to a diff from the empty document.

## Usage

``` r
am_reset_diff_cursor(doc)
```

## Arguments

- doc:

  An Automerge document

## Value

The document `doc` (invisibly).

## See also

[`am_diff_incremental()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff_incremental.md),
[`am_update_diff_cursor()`](https://posit-dev.github.io/automerge-r/dev/reference/am_update_diff_cursor.md)

## Examples

``` r
doc <- am_create()
am_put(doc, AM_ROOT, "key", "value")
am_commit(doc)
am_update_diff_cursor(doc)

am_reset_diff_cursor(doc)
length(am_diff_incremental(doc)) > 0L  # TRUE: full diff again
#> [1] TRUE

am_close(doc)
```
