# Fork a document for use by a different author

Creates a fork of a document whose local identity is `author`. An author
is a free-form byte string identifying a person (as opposed to an actor
ID, which identifies a device or replica). The author is recorded in the
fork's changes and propagates to other documents when they are merged or
synced.

## Usage

``` r
am_fork_author(doc, author)
```

## Arguments

- doc:

  An Automerge document

- author:

  Author identity. A character string (its bytes are used) or a raw
  vector.

## Value

An external pointer to the forked document with class
`c("am_doc", "automerge")`.

## See also

[`am_fork()`](https://posit-dev.github.io/automerge-r/dev/reference/am_fork.md),
[`am_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author.md),
[`am_authors()`](https://posit-dev.github.io/automerge-r/dev/reference/am_authors.md)

## Examples

``` r
doc <- am_create()
am_put(doc, AM_ROOT, "key", "value")
am_commit(doc)

fork <- am_fork_author(doc, "alice")
am_put(fork, AM_ROOT, "from_alice", TRUE)
am_commit(fork)

am_close(doc)
am_close(fork)
```
