# Get the author identities recorded in a document

Returns every author recorded in a document: the local author (if any)
and the authors of all merged or synced changes.

## Usage

``` r
am_authors(doc)
```

## Arguments

- doc:

  An Automerge document

## Value

A list of raw vectors (author bytes), or an empty list if no authors are
recorded.

## See also

[`am_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author.md),
[`am_author_hex()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_hex.md)

## Examples

``` r
doc <- am_create()
fork <- am_fork_author(doc, "alice")
am_put(fork, AM_ROOT, "key", "value")
am_commit(fork)
am_merge(doc, fork)

authors <- am_authors(doc)
rawToChar(authors[[1]])  # "alice"
#> [1] "alice"

am_close(doc)
am_close(fork)
```
