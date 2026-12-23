use automerge as am;

use crate::actor_id::{to_actor_id, AMactorId};
use crate::byte_span::AMbyteSpan;
use crate::doc::utils::{to_doc, to_doc_mut};
use crate::doc::AMdoc;
use crate::items::AMitems;
use crate::result::{to_result, AMresult};

pub(crate) fn to_author(author: &AMbyteSpan) -> am::Author<'static> {
    am::Author::from(Vec::<u8>::from(author))
}

/// \memberof AMdoc
/// \brief Forks a document for use by a different author, committing any
///        pending operations first.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] author The author identity for the fork as an `AMbyteSpan`
///                   struct.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_DOC` item.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
/// author must be a byte array of length `>= author.count`
#[no_mangle]
pub unsafe extern "C" fn AMforkWithAuthor(doc: *mut AMdoc, author: AMbyteSpan) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    to_result(doc.fork_with_author(Some(to_author(&author))))
}

/// \memberof AMdoc
/// \brief Gets the author identities recorded in a document.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \return A pointer to an `AMresult` struct with `AM_VAL_TYPE_BYTES` items.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
#[no_mangle]
pub unsafe extern "C" fn AMgetAuthors(doc: *const AMdoc) -> *mut AMresult {
    let doc = to_doc!(doc);
    to_result(doc.get_authors())
}

/// \memberof AMdoc
/// \brief Gets the local author identity of a document.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_BYTES` item
///         or no items if the document has no local author.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
#[no_mangle]
pub unsafe extern "C" fn AMgetAuthor(doc: *const AMdoc) -> *mut AMresult {
    let doc = to_doc!(doc);
    to_result(doc.get_author().cloned())
}

/// \memberof AMdoc
/// \brief Gets the author identity associated with an actor.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] actor_id A pointer to an `AMactorId` struct.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_BYTES` item
///         or no items if the actor has no associated author.
/// \pre \p doc `!= NULL`
/// \pre \p actor_id `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
/// actor_id must be a valid pointer to an AMactorId
#[no_mangle]
pub unsafe extern "C" fn AMgetAuthorForActor(
    doc: *const AMdoc,
    actor_id: *const AMactorId,
) -> *mut AMresult {
    let doc = to_doc!(doc);
    let actor_id = to_actor_id!(actor_id);
    to_result(doc.get_author_for_actor(actor_id.as_ref()))
}

/// \memberof AMdoc
/// \brief Gets the actor identifiers associated with an author.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] author An author identity as an `AMbyteSpan` struct.
/// \return A pointer to an `AMresult` struct with `AM_VAL_TYPE_ACTOR_ID`
///         items.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
/// author must be a byte array of length `>= author.count`
#[no_mangle]
pub unsafe extern "C" fn AMgetActorsForAuthor(
    doc: *const AMdoc,
    author: AMbyteSpan,
) -> *mut AMresult {
    let doc = to_doc!(doc);
    to_result(doc.get_actors_for_author(&to_author(&author)))
}

/// \memberof AMdoc
/// \brief Masks all changes made by an author after the given heads, hiding
///        them from reads while they remain recorded and synced.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] author An author identity as an `AMbyteSpan` struct.
/// \param[in] heads A pointer to an `AMitems` struct with
///                  `AM_VAL_TYPE_CHANGE_HASH` items or `NULL` to mask all of
///                  the author's changes.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_VOID` item.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
/// author must be a byte array of length `>= author.count`
/// heads must be a valid pointer to an AMitems or std::ptr::null()
#[no_mangle]
pub unsafe extern "C" fn AMmaskAuthor(
    doc: *mut AMdoc,
    author: AMbyteSpan,
    heads: *const AMitems,
) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    let heads = match heads.as_ref() {
        Some(heads) => match Vec::<am::ChangeHash>::try_from(heads) {
            Ok(heads) => heads,
            Err(e) => return AMresult::error(&e.to_string()).into(),
        },
        None => Vec::<am::ChangeHash>::new(),
    };
    doc.mask_author(to_author(&author), &heads);
    to_result(Ok::<(), am::AutomergeError>(()))
}

/// \memberof AMdoc
/// \brief Reveals all changes of a masked author.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] author An author identity as an `AMbyteSpan` struct.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_VOID` item.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
/// author must be a byte array of length `>= author.count`
#[no_mangle]
pub unsafe extern "C" fn AMrevealAuthor(doc: *mut AMdoc, author: AMbyteSpan) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    doc.reveal_author(&to_author(&author));
    to_result(Ok::<(), am::AutomergeError>(()))
}

/// \memberof AMdoc
/// \brief Whether an author is currently masked.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] author An author identity as an `AMbyteSpan` struct.
/// \return `true` if \p author is masked in \p doc and `false` otherwise.
/// \pre \p doc `!= NULL`
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
/// author must be a byte array of length `>= author.count`
#[no_mangle]
pub unsafe extern "C" fn AMisAuthorMasked(doc: *const AMdoc, author: AMbyteSpan) -> bool {
    match doc.as_ref() {
        Some(doc) => doc.is_author_masked(&to_author(&author)),
        None => false,
    }
}
