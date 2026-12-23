# Mask an author's changes

Hides an author's changes from reads while they remain recorded in the
document and continue to sync. Use
[`am_author_reveal()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_reveal.md)
to make them visible again.

## Usage

``` r
am_author_mask(doc, author, heads = NULL)
```

## Arguments

- doc:

  An Automerge document

- author:

  Author identity. A character string (its bytes are used) or a raw
  vector.

- heads:

  `NULL` (default) to mask all of the author's changes, or a list of raw
  vectors (change hashes) to mask only the author's changes after those
  heads.

## Value

The document `doc` (invisibly).

## See also

[`am_author_reveal()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_reveal.md),
[`am_author_is_masked()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_is_masked.md)

## Examples

``` r
doc <- am_create()
fork <- am_fork_author(doc, "alice")
am_put(fork, AM_ROOT, "secret", "hidden")
am_commit(fork)
am_merge(doc, fork)

doc$secret  # "hidden"
#> [1] "hidden"
am_author_mask(doc, "alice")
doc$secret  # NULL (masked)
#> NULL
am_author_reveal(doc, "alice")
doc$secret  # "hidden" again
#> [1] "hidden"

am_close(doc)
am_close(fork)
```
