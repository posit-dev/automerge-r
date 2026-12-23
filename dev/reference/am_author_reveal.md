# Reveal a masked author's changes

Makes all changes of a previously masked author visible again. See
[`am_author_mask()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_mask.md).

## Usage

``` r
am_author_reveal(doc, author)
```

## Arguments

- doc:

  An Automerge document

- author:

  Author identity. A character string (its bytes are used) or a raw
  vector.

## Value

The document `doc` (invisibly).

## See also

[`am_author_mask()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_mask.md),
[`am_author_is_masked()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_is_masked.md)

## Examples

``` r
doc <- am_create()
am_author_reveal(doc, "alice")
am_author_is_masked(doc, "alice")  # FALSE
#> [1] FALSE

am_close(doc)
```
