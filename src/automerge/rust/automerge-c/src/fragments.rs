use automerge as am;

use crate::byte_span::AMbyteSpan;
use crate::doc::utils::to_doc_mut;
use crate::doc::AMdoc;
use crate::item::{AMitem, Value};
use crate::items::AMitems;
use crate::result::{to_result, AMresult};

macro_rules! to_fragment {
    ($handle:expr) => {{
        match $handle.as_ref() {
            Some(b) => b,
            None => return AMresult::error("Invalid `AMfragment*`").into(),
        }
    }};
}

/// \struct AMfragment
/// \installed_headerfile
/// \brief A section of a document's change graph identified by its head hash.
///
/// EXPERIMENTAL: this API may change or be removed without warning.
pub struct AMfragment {
    body: am::Fragment,
}

impl AMfragment {
    pub fn new(fragment: am::Fragment) -> Self {
        Self { body: fragment }
    }
}

impl AsRef<am::Fragment> for AMfragment {
    fn as_ref(&self) -> &am::Fragment {
        &self.body
    }
}

fn fragment_items(fragments: Vec<am::Fragment>) -> *mut AMresult {
    AMresult::items(
        fragments
            .into_iter()
            .map(|fragment| AMitem::from(Value::Fragment(AMfragment::new(fragment))))
            .collect(),
    )
    .into()
}

/// \memberof AMdoc
/// \brief Gets the fragments covering a document's history at the given
///        levels, ordered oldest to newest.
///
/// A fragment's level is the hash-hardness level of its head; level zero
/// denotes a loose change. The level bounds are inclusive.
///
/// EXPERIMENTAL: this API may change or be removed without warning.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] min_level The minimum fragment level to include.
/// \param[in] max_level The maximum fragment level to include.
/// \return A pointer to an `AMresult` struct with `AM_VAL_TYPE_FRAGMENT`
///         items.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
#[no_mangle]
pub unsafe extern "C" fn AMfragments(
    doc: *mut AMdoc,
    min_level: usize,
    max_level: usize,
) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    fragment_items(doc.fragments(min_level..=max_level))
}

/// \memberof AMdoc
/// \brief Gets the fragments covering the changes published since \p heads
///        at the given levels, ordered oldest to newest.
///
/// In an attested document this selects from the published cover only; pass
/// heads obtained from `AMpublishedHeads()`. In an unattested document all
/// applied changes are treated as published. A covering fragment is included
/// whole whenever any of its members lies outside the causal past of
/// \p heads. The level bounds are inclusive.
///
/// EXPERIMENTAL: this API may change or be removed without warning.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] heads A pointer to an `AMitems` struct with
///                  `AM_VAL_TYPE_CHANGE_HASH` items or `NULL` for the empty
///                  document.
/// \param[in] min_level The minimum fragment level to include.
/// \param[in] max_level The maximum fragment level to include.
/// \return A pointer to an `AMresult` struct with `AM_VAL_TYPE_FRAGMENT`
///         items.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
/// heads must be a valid pointer to an AMitems or std::ptr::null()
#[no_mangle]
pub unsafe extern "C" fn AMfragmentsSince(
    doc: *mut AMdoc,
    heads: *const AMitems,
    min_level: usize,
    max_level: usize,
) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    let heads = match heads.as_ref() {
        Some(heads) => match Vec::<am::ChangeHash>::try_from(heads) {
            Ok(heads) => heads,
            Err(e) => return AMresult::error(&e.to_string()).into(),
        },
        None => Vec::<am::ChangeHash>::new(),
    };
    fragment_items(doc.fragments_since(&heads, min_level..=max_level))
}

/// \memberof AMdoc
/// \brief Gets the fragment of a document with the given head hash.
///
/// EXPERIMENTAL: this API may change or be removed without warning.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] head The 32-byte head hash as an `AMbyteSpan` struct.
/// \return A pointer to an `AMresult` struct with one `AM_VAL_TYPE_FRAGMENT`
///         item, or no items when the document has no such fragment.
/// \pre \p doc `!= NULL`
/// \pre \p head must be a byte array of length `>= head.count`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
/// head must be a byte array of length `>= head.count`
#[no_mangle]
pub unsafe extern "C" fn AMgetFragment(doc: *mut AMdoc, head: AMbyteSpan) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    let head = match am::ChangeHash::try_from(&head) {
        Ok(head) => head,
        Err(e) => return AMresult::error(&e.to_string()).into(),
    };
    to_result(doc.get_fragment(head))
}

/// \memberof AMdoc
/// \brief Encodes each fragment with the given head hash as bytes, either as
///        a single change (level-0 fragments with one member) or as a bundle.
///
/// The head hashes select canonical fragments of \p doc, as returned by
/// `AMfragments()` / `AMfragmentsSince()`; in an attested document each
/// content chunk is immediately followed by its complete signature chunk.
///
/// EXPERIMENTAL: this API may change or be removed without warning.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] heads A pointer to an `AMitems` struct with
///                  `AM_VAL_TYPE_CHANGE_HASH` items.
/// \return A pointer to an `AMresult` struct with one `AM_VAL_TYPE_BYTES`
///         item per fragment, positionally matched to \p heads, or an error
///         when the document has no fragment with one of the head hashes.
/// \pre \p doc `!= NULL`
/// \pre \p heads `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
/// heads must be a valid pointer to an AMitems
#[no_mangle]
pub unsafe extern "C" fn AMbundleFragments(
    doc: *mut AMdoc,
    heads: *const AMitems,
) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    let heads = match heads.as_ref() {
        Some(heads) => match Vec::<am::ChangeHash>::try_from(heads) {
            Ok(heads) => heads,
            Err(e) => return AMresult::error(&e.to_string()).into(),
        },
        None => return AMresult::error("Invalid `AMitems*`").into(),
    };
    let mut fragments = Vec::with_capacity(heads.len());
    for head in heads {
        match doc.get_fragment(head) {
            Some(fragment) => fragments.push(fragment),
            None => {
                return AMresult::error(&format!("No fragment with head {head}")).into();
            }
        }
    }
    AMresult::items(
        doc.bundle_fragments(fragments)
            .into_iter()
            .map(|bytes| am::Value::bytes(bytes).into())
            .collect(),
    )
    .into()
}

/// \memberof AMdoc
/// \brief Applies encoded fragment bytes, as produced by
///        `AMbundleFragments()`, to a document.
///
/// Each item holds one change or bundle chunk with an optional trailing
/// signatures chunk. In an attested document each group must carry its own
/// valid proof; in an unattested document any group carrying attached
/// signatures is rejected. Already-applied changes are ignored.
///
/// EXPERIMENTAL: this API may change or be removed without warning.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] bytes A pointer to an `AMitems` struct with
///                  `AM_VAL_TYPE_BYTES` items.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_VOID` item.
/// \pre \p doc `!= NULL`
/// \pre \p bytes `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
/// bytes must be a valid pointer to an AMitems
#[no_mangle]
pub unsafe extern "C" fn AMapplyFragments(doc: *mut AMdoc, bytes: *const AMitems) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    let groups = match bytes.as_ref() {
        Some(bytes) => {
            let mut groups = Vec::with_capacity(bytes.as_ref().len());
            for item in bytes.as_ref().iter() {
                match <&am::ScalarValue>::try_from(item) {
                    Ok(am::ScalarValue::Bytes(bytes)) => groups.push(bytes.clone()),
                    Ok(_) => {
                        return AMresult::error("Invalid fragment bytes item type").into();
                    }
                    Err(e) => return AMresult::error(&e.to_string()).into(),
                }
            }
            groups
        }
        None => return AMresult::error("Invalid `AMitems*`").into(),
    };
    to_result(doc.apply_changes(groups))
}

/// \memberof AMfragment
/// \brief Gets the head hash of a fragment.
///
/// \param[in] fragment A pointer to an `AMfragment` struct.
/// \return A pointer to an `AMresult` struct with an
///         `AM_VAL_TYPE_CHANGE_HASH` item.
/// \pre \p fragment `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// fragment must be a valid pointer to an AMfragment
#[no_mangle]
pub unsafe extern "C" fn AMfragmentHead(fragment: *const AMfragment) -> *mut AMresult {
    let fragment = to_fragment!(fragment);
    to_result(fragment.as_ref().head)
}

/// \memberof AMfragment
/// \brief Gets the hash-hardness level of a fragment's head; zero for a
///        loose change.
///
/// \param[in] fragment A pointer to an `AMfragment` struct.
/// \return The level of the fragment, or `0` for an invalid pointer.
/// \pre \p fragment `!= NULL`
/// \internal
///
/// # Safety
/// fragment must be a valid pointer to an AMfragment
#[no_mangle]
pub unsafe extern "C" fn AMfragmentLevel(fragment: *const AMfragment) -> usize {
    match fragment.as_ref() {
        Some(fragment) => fragment.as_ref().level,
        None => 0,
    }
}

/// \memberof AMfragment
/// \brief Gets the change hashes a fragment covers, including its head.
///
/// \param[in] fragment A pointer to an `AMfragment` struct.
/// \return A pointer to an `AMresult` struct with `AM_VAL_TYPE_CHANGE_HASH`
///         items.
/// \pre \p fragment `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// fragment must be a valid pointer to an AMfragment
#[no_mangle]
pub unsafe extern "C" fn AMfragmentMembers(fragment: *const AMfragment) -> *mut AMresult {
    let fragment = to_fragment!(fragment);
    to_result(fragment.as_ref().members.clone())
}

/// \memberof AMfragment
/// \brief Gets the boundary of a fragment: the maximal strict ancestors at
///        or above its level, whose combined causal past is excluded from
///        its members.
///
/// \param[in] fragment A pointer to an `AMfragment` struct.
/// \return A pointer to an `AMresult` struct with `AM_VAL_TYPE_CHANGE_HASH`
///         items.
/// \pre \p fragment `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// fragment must be a valid pointer to an AMfragment
#[no_mangle]
pub unsafe extern "C" fn AMfragmentBoundary(fragment: *const AMfragment) -> *mut AMresult {
    let fragment = to_fragment!(fragment);
    to_result(fragment.as_ref().boundary.clone())
}

/// \memberof AMfragment
/// \brief Gets the checkpoints of a fragment: its non-zero-level members
///        strictly below its own level.
///
/// \param[in] fragment A pointer to an `AMfragment` struct.
/// \return A pointer to an `AMresult` struct with `AM_VAL_TYPE_CHANGE_HASH`
///         items.
/// \pre \p fragment `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// fragment must be a valid pointer to an AMfragment
#[no_mangle]
pub unsafe extern "C" fn AMfragmentCheckpoints(fragment: *const AMfragment) -> *mut AMresult {
    let fragment = to_fragment!(fragment);
    to_result(fragment.as_ref().checkpoints.clone())
}
