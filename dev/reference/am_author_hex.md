# Encode an author identity as a hex string

Formats author bytes as a hexadecimal string, mirroring how actor IDs
are conventionally displayed by
[`am_get_actor_hex()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_actor_hex.md).

## Usage

``` r
am_author_hex(author)
```

## Arguments

- author:

  Author identity. A character string (its bytes are used) or a raw
  vector.

## Value

A character string: the hex encoding of the author bytes.

## See also

[`am_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author.md),
[`am_authors()`](https://posit-dev.github.io/automerge-r/dev/reference/am_authors.md),
[`am_get_actor_hex()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_actor_hex.md)

## Examples

``` r
am_author_hex("alice")  # "616c696365"
#> [1] "616c696365"
```
