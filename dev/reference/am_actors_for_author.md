# Get the actors associated with an author

Looks up all actor IDs recorded for an author identity. Each author
typically corresponds to several actors (one per device or replica).

## Usage

``` r
am_actors_for_author(doc, author)
```

## Arguments

- doc:

  An Automerge document

- author:

  Author identity. A character string (its bytes are used) or a raw
  vector.

## Value

A list of raw vectors (actor ID bytes), or an empty list if the author
is not recorded in the document.

## See also

[`am_author_for_actor()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_for_actor.md),
[`am_authors()`](https://posit-dev.github.io/automerge-r/dev/reference/am_authors.md)

## Examples

``` r
doc <- am_create()
fork <- am_fork_author(doc, "alice")
am_put(fork, AM_ROOT, "key", "value")
am_commit(fork)
am_merge(doc, fork)

am_actors_for_author(doc, "alice")
#> [[1]]
#>  [1] 52 b2 d1 66 06 2b bb d1 d8 17 be 77 53 e4 2a db
#> 

am_close(doc)
am_close(fork)
```
