# Test whether a document has unpublished changes

Reports whether locally committed changes remain unpublished. In an
unattested document this is always `FALSE`, as publication state only
exists for attested documents.

## Usage

``` r
am_has_unpublished_changes(doc)
```

## Arguments

- doc:

  An Automerge document

## Value

`TRUE` if there are unpublished changes, otherwise `FALSE`.

## See also

[`am_published_heads()`](https://posit-dev.github.io/automerge-r/dev/reference/am_published_heads.md)

## Examples

``` r
doc <- am_create()
am_has_unpublished_changes(doc)  # FALSE
#> [1] FALSE

am_close(doc)
```
