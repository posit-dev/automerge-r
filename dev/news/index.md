# Changelog

## automerge (development version)

- Updates vendored automerge library to 0.13.0.

- Adds
  [`am_anonymize()`](https://posit-dev.github.io/automerge-r/dev/reference/am_anonymize.md)
  for anonymized copies of documents, with an optional seed for
  reproducible output.

- Adds author identity functions
  [`am_fork_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_fork_author.md),
  [`am_authors()`](https://posit-dev.github.io/automerge-r/dev/reference/am_authors.md),
  [`am_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author.md),
  [`am_author_for_actor()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_for_actor.md),
  [`am_actors_for_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_actors_for_author.md)
  and
  [`am_author_hex()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_hex.md),
  plus author masking via
  [`am_author_mask()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_mask.md),
  [`am_author_reveal()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_reveal.md)
  and
  [`am_author_is_masked()`](https://posit-dev.github.io/automerge-r/dev/reference/am_author_is_masked.md).

- Adds publication state functions
  [`am_has_unpublished_changes()`](https://posit-dev.github.io/automerge-r/dev/reference/am_has_unpublished_changes.md)
  and
  [`am_published_heads()`](https://posit-dev.github.io/automerge-r/dev/reference/am_published_heads.md).

- Adds view points and diffs:
  [`am_view_point()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_point.md),
  [`am_view_at()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_at.md),
  [`am_view_heads()`](https://posit-dev.github.io/automerge-r/dev/reference/am_view_heads.md)
  and
  [`am_diff()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff.md)
  describe the changes between two views of a document as structured
  patch data.

- Adds
  [`am_diff_incremental()`](https://posit-dev.github.io/automerge-r/dev/reference/am_diff_incremental.md)
  for cheap repeated observation of a document, tracked with
  [`am_update_diff_cursor()`](https://posit-dev.github.io/automerge-r/dev/reference/am_update_diff_cursor.md)
  and
  [`am_reset_diff_cursor()`](https://posit-dev.github.io/automerge-r/dev/reference/am_reset_diff_cursor.md).

- Adds attestation and signatures: documents created with
  [`am_doc_create_attested()`](https://posit-dev.github.io/automerge-r/dev/reference/am_doc_create_attested.md)
  (or loaded with
  [`am_load_attested()`](https://posit-dev.github.io/automerge-r/dev/reference/am_load_attested.md))
  commit under an Ed25519 author key and publish local changes once
  signatures are inserted.
  [`am_signing_requests()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signing_requests.md)
  and
  [`am_signatures_insert()`](https://posit-dev.github.io/automerge-r/dev/reference/am_signatures_insert.md)
  drive the flow;
  [`am_attestation_keygen()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_keygen.md),
  [`am_attestation_author()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_author.md),
  [`am_attestation_sign()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_sign.md)
  and
  [`am_attestation_verify()`](https://posit-dev.github.io/automerge-r/dev/reference/am_attestation_verify.md)
  provide the key handling, while also accepting signatures from any
  external Ed25519 signer.

## automerge 0.5.0

CRAN release: 2026-07-08

- Building the bundled automerge library from source no longer requires
  CMake.

- Updates vendored automerge library to 0.10.0.

## automerge 0.4.0

CRAN release: 2026-02-26

- [`am_text_update()`](https://posit-dev.github.io/automerge-r/dev/reference/am_text_update.md)
  no longer requires the `old_text` argument; the current text content
  is now read from the document automatically.

- [`am_text_content()`](https://posit-dev.github.io/automerge-r/dev/reference/am_text_content.md)
  gains a `heads` parameter for historical text queries.

- Functions accepting a `heads` parameter now support multiple heads.

- Fixes additional Valgrind false positive in vendored automerge
  library.

## automerge 0.3.1

CRAN release: 2026-02-19

- Adds [`print()`](https://rdrr.io/r/base/print.html) method for
  `am_change` objects.

- Removes vendored `tinyvec` dependency to fix Valgrind false positive.

## automerge 0.3.0

CRAN release: 2026-02-17

- Change-returning functions
  ([`am_get_changes()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_changes.md),
  [`am_get_last_local_change()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_last_local_change.md),
  [`am_get_change_by_hash()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_change_by_hash.md),
  [`am_get_changes_added()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_changes_added.md))
  now return `am_change` objects instead of raw vectors.

- Removes `am_get_history()`. Use
  [`am_get_changes()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_changes.md)
  instead, which returns the full change history when called without
  `heads`.

- Renames `am_sync_state_new()` to
  [`am_sync_state()`](https://posit-dev.github.io/automerge-r/dev/reference/am_sync_state.md).

- Adds change introspection functions:
  [`am_change_hash()`](https://posit-dev.github.io/automerge-r/dev/reference/am_change_hash.md),
  [`am_change_message()`](https://posit-dev.github.io/automerge-r/dev/reference/am_change_message.md),
  [`am_change_time()`](https://posit-dev.github.io/automerge-r/dev/reference/am_change_time.md),
  [`am_change_actor_id()`](https://posit-dev.github.io/automerge-r/dev/reference/am_change_actor_id.md),
  [`am_change_seq()`](https://posit-dev.github.io/automerge-r/dev/reference/am_change_seq.md),
  [`am_change_deps()`](https://posit-dev.github.io/automerge-r/dev/reference/am_change_deps.md),
  and
  [`am_change_size()`](https://posit-dev.github.io/automerge-r/dev/reference/am_change_size.md)
  for extracting metadata from changes.
  [`am_change_to_bytes()`](https://posit-dev.github.io/automerge-r/dev/reference/am_change_to_bytes.md)
  and
  [`am_change_from_bytes()`](https://posit-dev.github.io/automerge-r/dev/reference/am_change_from_bytes.md)
  enable serialization round-trips.

- [`am_cursor()`](https://posit-dev.github.io/automerge-r/dev/reference/am_cursor.md),
  [`am_cursor_position()`](https://posit-dev.github.io/automerge-r/dev/reference/am_cursor_position.md),
  [`am_marks()`](https://posit-dev.github.io/automerge-r/dev/reference/am_marks.md),
  and
  [`am_marks_at()`](https://posit-dev.github.io/automerge-r/dev/reference/am_marks_at.md)
  gain a `heads` parameter for querying at historical document states.

- Adds cursor serialization and comparison:
  [`am_cursor_to_bytes()`](https://posit-dev.github.io/automerge-r/dev/reference/am_cursor_to_bytes.md),
  [`am_cursor_from_bytes()`](https://posit-dev.github.io/automerge-r/dev/reference/am_cursor_from_bytes.md),
  [`am_cursor_to_string()`](https://posit-dev.github.io/automerge-r/dev/reference/am_cursor_to_string.md),
  [`am_cursor_from_string()`](https://posit-dev.github.io/automerge-r/dev/reference/am_cursor_from_string.md),
  and
  [`am_cursor_equal()`](https://posit-dev.github.io/automerge-r/dev/reference/am_cursor_equal.md).

- Adds incremental save/load:
  [`am_save_incremental()`](https://posit-dev.github.io/automerge-r/dev/reference/am_save_incremental.md)
  and
  [`am_load_incremental()`](https://posit-dev.github.io/automerge-r/dev/reference/am_load_incremental.md)
  for exchanging only new changes since the last save.

- Adds conflict inspection:
  [`am_map_get_all()`](https://posit-dev.github.io/automerge-r/dev/reference/am_map_get_all.md)
  and
  [`am_list_get_all()`](https://posit-dev.github.io/automerge-r/dev/reference/am_list_get_all.md)
  for retrieving all conflicting values at a key or index after
  concurrent edits.

- Adds range queries:
  [`am_map_range()`](https://posit-dev.github.io/automerge-r/dev/reference/am_map_range.md)
  for retrieving map entries within a key range,
  [`am_list_range()`](https://posit-dev.github.io/automerge-r/dev/reference/am_list_range.md)
  for retrieving a subrange of list items, and
  [`am_items()`](https://posit-dev.github.io/automerge-r/dev/reference/am_items.md)
  for getting all key-value entries from any object.

- Adds
  [`am_mark_clear()`](https://posit-dev.github.io/automerge-r/dev/reference/am_mark_clear.md)
  for removing marks from text ranges.

- Adds sync state serialization:
  [`am_sync_state_encode()`](https://posit-dev.github.io/automerge-r/dev/reference/am_sync_state_encode.md)
  and
  [`am_sync_state_decode()`](https://posit-dev.github.io/automerge-r/dev/reference/am_sync_state_decode.md)
  for persisting sync state across sessions.

- Adds
  [`am_load_changes()`](https://posit-dev.github.io/automerge-r/dev/reference/am_load_changes.md)
  for decomposing saved document bytes into individual changes, and
  [`am_get_missing_deps()`](https://posit-dev.github.io/automerge-r/dev/reference/am_get_missing_deps.md)
  for checking document completeness.

- Adds document utilities:
  [`am_clone()`](https://posit-dev.github.io/automerge-r/dev/reference/am_clone.md)
  for deep copying (preserving actor ID),
  [`am_equal()`](https://posit-dev.github.io/automerge-r/dev/reference/am_equal.md)
  for testing document equality,
  [`am_pending_ops()`](https://posit-dev.github.io/automerge-r/dev/reference/am_pending_ops.md)
  for counting uncommitted operations, and
  [`am_commit_empty()`](https://posit-dev.github.io/automerge-r/dev/reference/am_commit_empty.md)
  for creating empty changes.

- Updates MSRV to 1.85.

## automerge 0.2.1

CRAN release: 2026-02-05

- Adds
  [`str.am_doc()`](https://posit-dev.github.io/automerge-r/dev/reference/str.am_doc.md)
  method to display the structure of an Automerge document.

- Adds
  [`am_close()`](https://posit-dev.github.io/automerge-r/dev/reference/am_close.md)
  for explicitly closing a document.

- Updates MSRV to 1.84.

## automerge 0.2.0

CRAN release: 2026-01-31

- Initial CRAN release.

## automerge 0.1.0

- Initial implementation.
