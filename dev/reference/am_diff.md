# Compare a document at two view points

Returns the patches that move a document from the `before` view to the
`after` view, describing "what changed?" as structured data. The view
points need not be chronological: if `after` precedes `before`, the
patches move the document backwards. Both view points must be captured
from `doc`.

## Usage

``` r
am_diff(doc, before, after = am_view_point(doc))
```

## Arguments

- doc:

  An Automerge document

- before:

  An `am_view_point` object at the beginning of the comparison.

- after:

  An `am_view_point` object at the end of the comparison. Defaults to
  the current view point.

## Value

A list of patches. Each patch is a named list with elements:

- `path`:

  A list of string map keys and integer list positions (1-based) from
  the root to the changed property. For `"insert"`, `"splice"`, `"mark"`
  and list/text `"delete"` patches the path ends at the containing
  object instead.

- `action`:

  The kind of change: `"put"`, `"insert"`, `"splice"`, `"increment"`,
  `"conflict"`, `"delete"` or `"mark"`.

Plus action-specific elements:

- `"put"`:

  `value` (the new value) and `conflict` (`TRUE` if the value resolves a
  conflict).

- `"insert"`:

  `index` (1-based position of the first inserted element), `values`
  (list of inserted values) and `conflicts` (logical vector, one per
  value).

- `"splice"`:

  `index` (0-based text position), `value` (inserted text) and `marks`
  (named list of active marks, or `NULL`).

- `"increment"`:

  `value` (the amount added to the counter, may be negative).

- `"delete"`:

  For deletes from a list or text object, `index` (position of the first
  removed element: 1-based for lists, 0-based for text) and `length`
  (count of elements removed). Map deletes carry only `path` and
  `action`.

- `"mark"`:

  `marks` (list of marks, each with `name`, `value`, `start` and `end`,
  as in
  [`am_marks()`](https://posit-dev.github.io/automerge-r/dev/reference/am_marks.md)).

## Note

A diff generally requires a sequential scan of the document's
operations. For repeated observation of a document, use
[`am_diff_incremental()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff_incremental.md),
which is cheap.

## See also

[`am_diff_incremental()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff_incremental.md),
[`am_view_point()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_point.md),
[`am_view_at()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_at.md)

## Examples

``` r
doc <- am_create()
am_put(doc, AM_ROOT, "title", "Todo")
am_commit(doc)

before <- am_view_point(doc)
am_put(doc, AM_ROOT, "done", TRUE)
am_commit(doc)

am_diff(doc, before)
#> [[1]]
#> [[1]]$path
#> [[1]]$path[[1]]
#> [1] "done"
#> 
#> 
#> [[1]]$action
#> [1] "put"
#> 
#> [[1]]$value
#> [1] TRUE
#> 
#> [[1]]$conflict
#> [1] FALSE
#> 
#> 
# [[1]]$path: list("done"), $action: "put", $value: TRUE, $conflict: FALSE

am_close(doc)
```
