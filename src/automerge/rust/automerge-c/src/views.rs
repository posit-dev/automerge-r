use automerge as am;
use automerge::ReadDoc;
use std::cell::RefCell;

use crate::byte_span::AMbyteSpan;
use crate::doc::utils::to_doc_mut;
use crate::doc::AMdoc;
use crate::index::AMindex;
use crate::item::{AMitem, Value};
use crate::items::AMitems;
use crate::obj::AMobjType;
use crate::result::{to_result, AMresult};

macro_rules! to_view_point {
    ($handle:expr) => {{
        match $handle.as_ref() {
            Some(b) => b,
            None => return AMresult::error("Invalid `AMviewPoint*`").into(),
        }
    }};
}

macro_rules! to_patch {
    ($handle:expr) => {{
        match $handle.as_ref() {
            Some(b) => b,
            None => return AMresult::error("Invalid `AMpatch*`").into(),
        }
    }};
}

/// \struct AMviewPoint
/// \installed_headerfile
/// \brief A position from which a document is read: a set of heads together
///        with the write frontier pinned at capture time.
///
/// A view point captured with `AMviewPointCapture()` keeps describing the
/// same view after a later `AMmaskAuthor()` or `AMrevealAuthor()`, while one
/// created from bare heads with `AMviewAt()` follows the document's current
/// write frontier.
#[derive(PartialEq)]
pub struct AMviewPoint {
    body: am::ViewPoint,
}

impl AMviewPoint {
    pub fn new(view_point: am::ViewPoint) -> Self {
        Self { body: view_point }
    }
}

impl AsRef<am::ViewPoint> for AMviewPoint {
    fn as_ref(&self) -> &am::ViewPoint {
        &self.body
    }
}

/// \struct AMpatch
/// \installed_headerfile
/// \brief A single change between two views of a document.
pub struct AMpatch {
    body: am::Patch,
    obj_type: am::ObjType,
    text: RefCell<Option<Box<str>>>,
}

impl AMpatch {
    pub fn new(patch: am::Patch, obj_type: am::ObjType) -> Self {
        Self {
            body: patch,
            obj_type,
            text: Default::default(),
        }
    }

    fn splice_text(&self) -> AMbyteSpan {
        let mut text = self.text.borrow_mut();
        match &self.body.action {
            am::PatchAction::SpliceText { value, .. } => text
                .insert(value.make_string().into_boxed_str())
                .as_bytes()
                .into(),
            _ => Default::default(),
        }
    }
}

impl AsRef<am::Patch> for AMpatch {
    fn as_ref(&self) -> &am::Patch {
        &self.body
    }
}

/// \ingroup enumerations
/// \enum AMpatchActionKind
/// \installed_headerfile
/// \brief The kind of change a patch describes.
#[derive(Eq, PartialEq)]
#[repr(C)]
pub enum AMpatchActionKind {
    /// An invalid patch, not an action signifier.
    Invalid = 0,
    /// A key was created or updated in a map.
    PutMap,
    /// An index in a sequence was updated.
    PutSeq,
    /// One or more elements were inserted into a sequence.
    Insert,
    /// Some text was spliced into a text object.
    SpliceText,
    /// A counter was incremented.
    Increment,
    /// A new conflict has appeared.
    Conflict,
    /// A key was deleted from a map.
    DeleteMap,
    /// One or more indices were removed from a sequence.
    DeleteSeq,
    /// Some marks within a text object were added or removed.
    Mark,
}

impl Default for AMpatchActionKind {
    fn default() -> Self {
        Self::Invalid
    }
}

fn prop_item(prop: &am::Prop) -> AMitem {
    match prop {
        am::Prop::Map(key) => key.clone().into(),
        am::Prop::Seq(index) => am::Value::uint(*index as u64).into(),
    }
}

fn path_items(patch: &am::Patch) -> Vec<AMitem> {
    use am::PatchAction::*;

    let mut items = Vec::with_capacity(patch.path.len() + 1);
    for (_, prop) in &patch.path {
        items.push(prop_item(prop));
    }
    // Actions addressing an existing property fold it into the path; the
    // positional actions (insert, delete, splice, mark) expose theirs
    // separately.
    match &patch.action {
        PutMap { key, .. } | DeleteMap { key } => items.push(key.clone().into()),
        PutSeq { index, .. } => items.push(am::Value::uint(*index as u64).into()),
        Increment { prop, .. } | Conflict { prop } => items.push(prop_item(prop)),
        _ => {}
    }
    items
}

fn patch_items(doc: &am::AutoCommit, patches: Vec<am::Patch>) -> Vec<AMitem> {
    patches
        .into_iter()
        .map(|patch| {
            let obj_type = doc.object_type(&patch.obj).unwrap_or(am::ObjType::Map);
            AMitem::from(Value::Patch(AMpatch::new(patch, obj_type)))
        })
        .collect()
}

/// \memberof AMdoc
/// \brief Captures the current view point of a document.
///
/// The captured view point carries the document's current heads and write
/// frontier, so it keeps describing the same view after a later
/// `AMmaskAuthor()` or `AMrevealAuthor()`.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \return A pointer to an `AMresult` struct with an
///         `AM_VAL_TYPE_VIEW_POINT` item.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
#[no_mangle]
pub unsafe extern "C" fn AMviewPointCapture(doc: *mut AMdoc) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    to_result(doc.view_point())
}

/// \memberof AMdoc
/// \brief Captures the view point of a document at the given heads.
///
/// The document's current write frontier is pinned to the view point, so it
/// keeps describing the same view after a later `AMmaskAuthor()` or
/// `AMrevealAuthor()`.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] heads A pointer to an `AMitems` struct with
///                  `AM_VAL_TYPE_CHANGE_HASH` items or `NULL` for the view of
///                  the empty document.
/// \return A pointer to an `AMresult` struct with an
///         `AM_VAL_TYPE_VIEW_POINT` item.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
/// heads must be a valid pointer to an AMitems or std::ptr::null()
#[no_mangle]
pub unsafe extern "C" fn AMviewAt(doc: *mut AMdoc, heads: *const AMitems) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    let heads = match heads.as_ref() {
        Some(heads) => match Vec::<am::ChangeHash>::try_from(heads) {
            Ok(heads) => heads,
            Err(e) => return AMresult::error(&e.to_string()).into(),
        },
        None => Vec::<am::ChangeHash>::new(),
    };
    to_result(doc.view_at(heads))
}

/// \memberof AMviewPoint
/// \brief Gets the heads of a view point.
///
/// \param[in] view_point A pointer to an `AMviewPoint` struct.
/// \return A pointer to an `AMresult` struct with `AM_VAL_TYPE_CHANGE_HASH`
///         items.
/// \pre \p view_point `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// view_point must be a valid pointer to an AMviewPoint
#[no_mangle]
pub unsafe extern "C" fn AMviewPointHeads(view_point: *const AMviewPoint) -> *mut AMresult {
    match view_point.as_ref() {
        Some(view_point) => to_result(view_point.as_ref().heads()),
        None => AMresult::error("Invalid `AMviewPoint*`").into(),
    }
}

/// \memberof AMdoc
/// \brief Compares a document at two view points, returning the patches
///        that move it from one view to the other.
///
/// The view points need not be chronological: if \p after precedes \p before,
/// the patches move the document backwards. This comparison generally
/// requires a sequential scan of the document's operations; use
/// `AMdiffIncremental()` for cheap repeated observation.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] before A pointer to an `AMviewPoint` struct at the beginning
///                   of the comparison.
/// \param[in] after A pointer to an `AMviewPoint` struct at the end of the
///                  comparison.
/// \return A pointer to an `AMresult` struct with `AM_VAL_TYPE_PATCH` items.
/// \pre \p doc `!= NULL`
/// \pre \p before `!= NULL`
/// \pre \p after `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
/// before must be a valid pointer to an AMviewPoint
/// after must be a valid pointer to an AMviewPoint
#[no_mangle]
pub unsafe extern "C" fn AMdiff(
    doc: *mut AMdoc,
    before: *const AMviewPoint,
    after: *const AMviewPoint,
) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    let before = to_view_point!(before);
    let after = to_view_point!(after);
    let patches = doc.diff(before.as_ref(), after.as_ref());
    AMresult::items(patch_items(doc, patches)).into()
}

/// \memberof AMdoc
/// \brief Returns the patches updating the view observed at the document's
///        diff cursor to the current view, then advances the cursor.
///
/// Before tracking starts with `AMupdateDiffCursor()`, or after
/// `AMresetDiffCursor()`, this falls back to a historical diff from the
/// empty document to the current view.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \return A pointer to an `AMresult` struct with `AM_VAL_TYPE_PATCH` items.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
#[no_mangle]
pub unsafe extern "C" fn AMdiffIncremental(doc: *mut AMdoc) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    let patches = doc.diff_incremental();
    AMresult::items(patch_items(doc, patches)).into()
}

/// \memberof AMdoc
/// \brief Sets a document's diff cursor to its current view point and begins
///        recording subsequent view changes for `AMdiffIncremental()`.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_VOID` item.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
#[no_mangle]
pub unsafe extern "C" fn AMupdateDiffCursor(doc: *mut AMdoc) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    doc.update_diff_cursor();
    to_result(Ok::<(), am::AutomergeError>(()))
}

/// \memberof AMdoc
/// \brief Erases a document's diff cursor and stops recording patches for
///        `AMdiffIncremental()`.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_VOID` item.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
#[no_mangle]
pub unsafe extern "C" fn AMresetDiffCursor(doc: *mut AMdoc) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    doc.reset_diff_cursor();
    to_result(Ok::<(), am::AutomergeError>(()))
}

/// \memberof AMpatch
/// \brief Gets the kind of change a patch describes.
///
/// \param[in] patch A pointer to an `AMpatch` struct.
/// \return An `AMpatchActionKind` enum tag.
/// \pre \p patch `!= NULL`
/// \internal
///
/// # Safety
/// patch must be a valid pointer to an AMpatch
#[no_mangle]
pub unsafe extern "C" fn AMpatchAction(patch: *const AMpatch) -> AMpatchActionKind {
    use am::PatchAction::*;

    match patch.as_ref().map(|patch| &patch.as_ref().action) {
        Some(PutMap { .. }) => AMpatchActionKind::PutMap,
        Some(PutSeq { .. }) => AMpatchActionKind::PutSeq,
        Some(Insert { .. }) => AMpatchActionKind::Insert,
        Some(SpliceText { .. }) => AMpatchActionKind::SpliceText,
        Some(Increment { .. }) => AMpatchActionKind::Increment,
        Some(Conflict { .. }) => AMpatchActionKind::Conflict,
        Some(DeleteMap { .. }) => AMpatchActionKind::DeleteMap,
        Some(DeleteSeq { .. }) => AMpatchActionKind::DeleteSeq,
        Some(Mark { .. }) => AMpatchActionKind::Mark,
        None => AMpatchActionKind::Invalid,
    }
}

/// \memberof AMpatch
/// \brief Gets the type of the object a patch modifies.
///
/// \param[in] patch A pointer to an `AMpatch` struct.
/// \return An `AMobjType` enum tag.
/// \pre \p patch `!= NULL`
/// \internal
///
/// # Safety
/// patch must be a valid pointer to an AMpatch
#[no_mangle]
pub unsafe extern "C" fn AMpatchObjType(patch: *const AMpatch) -> AMobjType {
    match patch.as_ref() {
        Some(patch) => AMobjType::from(&patch.obj_type),
        None => Default::default(),
    }
}

/// \memberof AMpatch
/// \brief Gets the path of a patch as a sequence of map keys and list
///        positions.
///
/// For actions addressing an existing property (put, delete, increment,
/// conflict) the property itself is included as the last item; for the
/// positional actions (insert, splice, mark) the path ends at the containing
/// object.
///
/// \param[in] patch A pointer to an `AMpatch` struct.
/// \return A pointer to an `AMresult` struct with `AM_VAL_TYPE_STR` items
///         for map keys and `AM_VAL_TYPE_UINT` items for 0-based list
///         positions.
/// \pre \p patch `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// patch must be a valid pointer to an AMpatch
#[no_mangle]
pub unsafe extern "C" fn AMpatchPath(patch: *const AMpatch) -> *mut AMresult {
    let patch = to_patch!(patch);
    AMresult::items(path_items(patch.as_ref())).into()
}

/// \memberof AMpatch
/// \brief Gets the value of a put patch.
///
/// \param[in] patch A pointer to an `AMpatch` struct with an
///                  `AM_PATCH_ACTION_KIND_PUT_MAP` or
///                  `AM_PATCH_ACTION_KIND_PUT_SEQ` action.
/// \return A pointer to an `AMresult` struct with a value item, or no items
///         for other actions.
/// \pre \p patch `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// patch must be a valid pointer to an AMpatch
#[no_mangle]
pub unsafe extern "C" fn AMpatchValue(patch: *const AMpatch) -> *mut AMresult {
    let patch = to_patch!(patch);
    match &patch.as_ref().action {
        am::PatchAction::PutMap { value, .. } | am::PatchAction::PutSeq { value, .. } => {
            AMresult::item(AMitem::exact(value.1.clone(), value.0.clone().into())).into()
        }
        _ => AMresult::default().into(),
    }
}

/// \memberof AMpatch
/// \brief Gets the values of an insert patch.
///
/// \param[in] patch A pointer to an `AMpatch` struct with an
///                  `AM_PATCH_ACTION_KIND_INSERT` action.
/// \return A pointer to an `AMresult` struct with one value item per
///         inserted element, or no items for other actions.
/// \pre \p patch `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// patch must be a valid pointer to an AMpatch
#[no_mangle]
pub unsafe extern "C" fn AMpatchValues(patch: *const AMpatch) -> *mut AMresult {
    let patch = to_patch!(patch);
    match &patch.as_ref().action {
        am::PatchAction::Insert { values, .. } => AMresult::items(
            values
                .iter()
                .map(|(value, obj_id, _)| AMitem::exact(obj_id.clone(), value.clone().into()))
                .collect(),
        )
        .into(),
        _ => AMresult::default().into(),
    }
}

/// \memberof AMpatch
/// \brief Gets the per-value conflict flags of an insert patch.
///
/// \param[in] patch A pointer to an `AMpatch` struct with an
///                  `AM_PATCH_ACTION_KIND_INSERT` action.
/// \return A pointer to an `AMresult` struct with one `AM_VAL_TYPE_BOOL`
///         item per inserted element, or no items for other actions.
/// \pre \p patch `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// patch must be a valid pointer to an AMpatch
#[no_mangle]
pub unsafe extern "C" fn AMpatchInsertConflicts(patch: *const AMpatch) -> *mut AMresult {
    let patch = to_patch!(patch);
    match &patch.as_ref().action {
        am::PatchAction::Insert { values, .. } => AMresult::items(
            values
                .iter()
                .map(|(_, _, conflict)| {
                    am::Value::Scalar(std::borrow::Cow::Owned(am::ScalarValue::Boolean(*conflict)))
                        .into()
                })
                .collect(),
        )
        .into(),
        _ => AMresult::default().into(),
    }
}

/// \memberof AMpatch
/// \brief Gets the conflict flag of a put patch.
///
/// \param[in] patch A pointer to an `AMpatch` struct with an
///                  `AM_PATCH_ACTION_KIND_PUT_MAP` or
///                  `AM_PATCH_ACTION_KIND_PUT_SEQ` action.
/// \return `true` if the put resolves a conflict and `false` otherwise.
/// \pre \p patch `!= NULL`
/// \internal
///
/// # Safety
/// patch must be a valid pointer to an AMpatch
#[no_mangle]
pub unsafe extern "C" fn AMpatchConflict(patch: *const AMpatch) -> bool {
    match patch.as_ref().map(|patch| &patch.as_ref().action) {
        Some(am::PatchAction::PutMap { conflict, .. })
        | Some(am::PatchAction::PutSeq { conflict, .. }) => *conflict,
        _ => false,
    }
}

/// \memberof AMpatch
/// \brief Gets the 0-based index of an insert, delete or splice patch.
///
/// For insert and delete patches the index is a list position; for splice
/// patches it is an inter-character text position.
///
/// \param[in] patch A pointer to an `AMpatch` struct.
/// \return The index of the patch, or `0` for other actions.
/// \pre \p patch `!= NULL`
/// \internal
///
/// # Safety
/// patch must be a valid pointer to an AMpatch
#[no_mangle]
pub unsafe extern "C" fn AMpatchIndex(patch: *const AMpatch) -> usize {
    use am::PatchAction::*;

    match patch.as_ref().map(|patch| &patch.as_ref().action) {
        Some(Insert { index, .. })
        | Some(DeleteSeq { index, .. })
        | Some(SpliceText { index, .. }) => *index,
        _ => 0,
    }
}

/// \memberof AMpatch
/// \brief Gets the count of list elements removed by a delete patch.
///
/// \param[in] patch A pointer to an `AMpatch` struct with an
///                  `AM_PATCH_ACTION_KIND_DELETE_SEQ` action.
/// \return The count of removed elements, or `0` for other actions.
/// \pre \p patch `!= NULL`
/// \internal
///
/// # Safety
/// patch must be a valid pointer to an AMpatch
#[no_mangle]
pub unsafe extern "C" fn AMpatchLength(patch: *const AMpatch) -> usize {
    match patch.as_ref().map(|patch| &patch.as_ref().action) {
        Some(am::PatchAction::DeleteSeq { length, .. }) => *length,
        _ => 0,
    }
}

/// \memberof AMpatch
/// \brief Gets the amount by which an increment patch changes a counter.
///
/// \param[in] patch A pointer to an `AMpatch` struct with an
///                  `AM_PATCH_ACTION_KIND_INCREMENT` action.
/// \return The (possibly negative) increment, or `0` for other actions.
/// \pre \p patch `!= NULL`
/// \internal
///
/// # Safety
/// patch must be a valid pointer to an AMpatch
#[no_mangle]
pub unsafe extern "C" fn AMpatchIncrement(patch: *const AMpatch) -> i64 {
    match patch.as_ref().map(|patch| &patch.as_ref().action) {
        Some(am::PatchAction::Increment { value, .. }) => *value,
        _ => 0,
    }
}

/// \memberof AMpatch
/// \brief Gets the text inserted by a splice patch.
///
/// \param[in] patch A pointer to an `AMpatch` struct with an
///                  `AM_PATCH_ACTION_KIND_SPLICE_TEXT` action.
/// \return A UTF-8 string view as an `AMbyteSpan` struct, empty for other
///         actions.
/// \pre \p patch `!= NULL`
/// \internal
///
/// # Safety
/// patch must be a valid pointer to an AMpatch
#[no_mangle]
pub unsafe extern "C" fn AMpatchText(patch: *const AMpatch) -> AMbyteSpan {
    match patch.as_ref() {
        Some(patch) => patch.splice_text(),
        None => Default::default(),
    }
}

/// \memberof AMpatch
/// \brief Gets the marks added or removed by a mark patch.
///
/// \param[in] patch A pointer to an `AMpatch` struct with an
///                  `AM_PATCH_ACTION_KIND_MARK` action.
/// \return A pointer to an `AMresult` struct with `AM_VAL_TYPE_MARK` items,
///         or no items for other actions.
/// \pre \p patch `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// patch must be a valid pointer to an AMpatch
#[no_mangle]
pub unsafe extern "C" fn AMpatchMarks(patch: *const AMpatch) -> *mut AMresult {
    let patch = to_patch!(patch);
    match &patch.as_ref().action {
        am::PatchAction::Mark { marks } => {
            AMresult::items(marks.iter().map(|mark| mark.clone().into()).collect()).into()
        }
        _ => AMresult::default().into(),
    }
}

/// \memberof AMpatch
/// \brief Gets the marks active over the span of a splice patch.
///
/// \param[in] patch A pointer to an `AMpatch` struct with an
///                  `AM_PATCH_ACTION_KIND_SPLICE_TEXT` action.
/// \return A pointer to an `AMresult` struct with one scalar value item per
///         active mark, keyed by the mark's name, or no items when no marks
///         are active or for other actions.
/// \pre \p patch `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// patch must be a valid pointer to an AMpatch
#[no_mangle]
pub unsafe extern "C" fn AMpatchSpliceMarks(patch: *const AMpatch) -> *mut AMresult {
    let patch = to_patch!(patch);
    match &patch.as_ref().action {
        am::PatchAction::SpliceText {
            marks: Some(marks), ..
        } => AMresult::items(
            marks
                .iter()
                .map(|(name, value)| {
                    AMitem::indexed(AMindex::Key(name.into()), am::ROOT, value.into())
                })
                .collect(),
        )
        .into(),
        _ => AMresult::default().into(),
    }
}
