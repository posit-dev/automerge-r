# Test whether an author is masked

Reports whether an author's changes are currently hidden by
[`am_author_mask()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_mask.md).

## Usage

``` r
am_author_is_masked(doc, author)
```

## Arguments

- doc:

  An Automerge document

- author:

  Author identity. A character string (its bytes are used) or a raw
  vector.

## Value

`TRUE` if the author is masked, otherwise `FALSE`.

## See also

[`am_author_mask()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_mask.md),
[`am_author_reveal()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_reveal.md)

## Examples

``` r
doc <- am_create()
am_author_is_masked(doc, "alice")  # FALSE
#> [1] FALSE

am_author_mask(doc, "alice")
am_author_is_masked(doc, "alice")  # TRUE
#> [1] TRUE

am_close(doc)
```
