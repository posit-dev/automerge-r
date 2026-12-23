# Get the local author identity of a document

Returns the author identity a document commits under, or `NULL` if it
has none (the default for documents created with
[`am_create()`](https://posit-dev.github.io/automerge-r/dev/reference/am_create.md)).

## Usage

``` r
am_author(doc)
```

## Arguments

- doc:

  An Automerge document

## Value

A raw vector (author bytes), or `NULL` if the document has no local
author.

## See also

[`am_fork_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_fork_author.md),
[`am_author_hex()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_hex.md)

## Examples

``` r
doc <- am_create()
am_author(doc)  # NULL
#> NULL

fork <- am_fork_author(doc, "alice")
rawToChar(am_author(fork))  # "alice"
#> [1] "alice"

am_close(doc)
am_close(fork)
```
