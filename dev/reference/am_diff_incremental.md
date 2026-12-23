# Get accumulated view changes and advance the diff cursor

Returns the patches updating the view observed at the document's diff
cursor to the current view, then advances the cursor. This is the cheap
way to observe a document repeatedly: unlike
[`am_diff()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff.md),
no scan of the document's history is needed once tracking is active.

## Usage

``` r
am_diff_incremental(doc)
```

## Arguments

- doc:

  An Automerge document

## Value

A list of patches, in the same shape as
[`am_diff()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff.md);
an empty list when the view has not changed.

## Details

Before tracking starts, or after
[`am_reset_diff_cursor()`](https://posit-dev.github.io/automerge-r/dev/reference/am_reset_diff_cursor.md),
the first call falls back to a diff from the empty document to the
current view. Call
[`am_update_diff_cursor()`](https://posit-dev.github.io/automerge-r/dev/reference/am_update_diff_cursor.md)
to start tracking from the current view without returning its patches.

## See also

[`am_diff()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff.md),
[`am_update_diff_cursor()`](https://posit-dev.github.io/automerge-r/dev/reference/am_update_diff_cursor.md),
[`am_reset_diff_cursor()`](https://posit-dev.github.io/automerge-r/dev/reference/am_reset_diff_cursor.md)

## Examples

``` r
doc <- am_create()
am_update_diff_cursor(doc)

am_put(doc, AM_ROOT, "key", "value")
am_commit(doc)
am_diff_incremental(doc)  # patches for "key" only
#> [[1]]
#> [[1]]$path
#> [[1]]$path[[1]]
#> [1] "key"
#> 
#> 
#> [[1]]$action
#> [1] "put"
#> 
#> [[1]]$value
#> [1] "value"
#> 
#> [[1]]$conflict
#> [1] FALSE
#> 
#> 

am_diff_incremental(doc)  # empty list: nothing changed since
#> list()

am_close(doc)
```
