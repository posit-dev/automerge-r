# Anonymize a document

Returns a copy of a document with its content and history anonymized.
The copy preserves the document structure — map keys are replaced but
the set of keys, list lengths and text lengths are retained — while all
scalar values, actor IDs, commit messages, timestamps and change hashes
are rewritten. Pending operations are committed first.

## Usage

``` r
am_anonymize(doc, seed = NULL)
```

## Arguments

- doc:

  An Automerge document

- seed:

  `NULL` (default) for random output, or a 32-byte raw vector for
  deterministic output: anonymizing the same document with the same seed
  always produces the same result.

## Value

A new Automerge document with class `c("am_doc", "automerge")`.

## Examples

``` r
doc <- am_create()
am_put(doc, AM_ROOT, "secret", "sensitive")
am_commit(doc, "private message")

anon <- am_anonymize(doc)
am_length(anon, AM_ROOT)  # 1 (structure preserved)
#> [1] 1
am_keys(anon, AM_ROOT)    # key rewritten
#> [1] "a\"%~\"k"

# Deterministic output with a seed
seed <- as.raw(1:32)
anon1 <- am_anonymize(doc, seed)
anon2 <- am_anonymize(doc, seed)
identical(am_save(anon1), am_save(anon2))  # TRUE
#> [1] TRUE

am_close(doc)
am_close(anon)
am_close(anon1)
am_close(anon2)
```
