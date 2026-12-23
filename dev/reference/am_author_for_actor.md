# Get the author associated with an actor

Looks up the author identity recorded for an actor ID, or `NULL` if the
actor has no associated author.

## Usage

``` r
am_author_for_actor(doc, actor_id)
```

## Arguments

- doc:

  An Automerge document

- actor_id:

  Actor ID as returned by
  [`am_get_actor()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_actor.md):
  a raw vector or hex string.

## Value

A raw vector (author bytes), or `NULL` if the actor has no associated
author.

## See also

[`am_actors_for_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_actors_for_author.md),
[`am_get_actor()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_actor.md)

## Examples

``` r
doc <- am_create()
fork <- am_fork_author(doc, "alice")
am_put(fork, AM_ROOT, "key", "value")
am_commit(fork)
am_merge(doc, fork)

rawToChar(am_author_for_actor(doc, am_get_actor(fork)))  # "alice"
#> [1] "alice"

am_close(doc)
am_close(fork)
```
