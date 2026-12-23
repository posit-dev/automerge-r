use automerge as am;
use std::cell::RefCell;

use crate::authors::to_author;
use crate::byte_span::AMbyteSpan;
use crate::doc::utils::to_doc_mut;
use crate::doc::AMdoc;
use crate::item::{AMitem, Value};
use crate::items::AMitems;
use crate::result::{to_result, AMresult};

fn to_fixed_bytes<const N: usize>(span: &AMbyteSpan, what: &str) -> Result<[u8; N], String> {
    Vec::<u8>::from(span)
        .try_into()
        .map_err(|_| format!("{what} must be {N} bytes"))
}

/// \struct AMsignatureOutcome
/// \installed_headerfile
/// \brief The outcome of inserting one signature into a document.
pub struct AMsignatureOutcome {
    body: am::SignatureInsertOutcome,
    error: RefCell<Option<Box<str>>>,
}

impl AMsignatureOutcome {
    pub fn new(outcome: am::SignatureInsertOutcome) -> Self {
        Self {
            body: outcome,
            error: Default::default(),
        }
    }

    fn error_message(&self) -> AMbyteSpan {
        let mut error = self.error.borrow_mut();
        match &self.body.result {
            Err(e) => error
                .insert(e.to_string().into_boxed_str())
                .as_bytes()
                .into(),
            Ok(_) => Default::default(),
        }
    }
}

impl AsRef<am::SignatureInsertOutcome> for AMsignatureOutcome {
    fn as_ref(&self) -> &am::SignatureInsertOutcome {
        &self.body
    }
}

/// \ingroup enumerations
/// \enum AMsignatureInsertStatus
/// \installed_headerfile
/// \brief The result of inserting one signature into a document.
#[derive(Eq, PartialEq)]
#[repr(C)]
pub enum AMsignatureInsertStatus {
    /// An invalid outcome, not a status signifier.
    Invalid = 0,
    /// A new verified signature was retained.
    Stored,
    /// The signature was already retained for its author and change.
    Duplicate,
    /// The per-change evidence budget was full; nothing changed.
    DroppedOverflow,
    /// The signature was rejected.
    Failed,
}

impl Default for AMsignatureInsertStatus {
    fn default() -> Self {
        Self::Invalid
    }
}

/// \memberof AMdoc
/// \brief Creates a new attested document whose local author is an Ed25519
///        public key.
///
/// \param[in] author The 32-byte Ed25519 public key as an `AMbyteSpan`
///                   struct.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_DOC` item.
/// \pre \p author must be a byte array of length `>= author.count`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// author must be a byte array of length `>= author.count`
#[no_mangle]
pub unsafe extern "C" fn AMcreateAttested(author: AMbyteSpan) -> *mut AMresult {
    match am::Config::default().attested(to_author(&author)) {
        Ok(config) => to_result(am::AutoCommit::from_config(config)),
        Err(e) => AMresult::error(&e.to_string()).into(),
    }
}

/// \memberof AMdoc
/// \brief Loads a document as an attested document whose local author is an
///        Ed25519 public key.
///
/// \param[in] src A pointer to an array of bytes.
/// \param[in] count The number of bytes in \p src to load.
/// \param[in] author The 32-byte Ed25519 public key as an `AMbyteSpan`
///                   struct.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_DOC` item.
/// \pre \p src `!= NULL`
/// \pre \p count `<=` the number of bytes allocated for \p src.
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// src must be a byte array of length `>= count`
/// author must be a byte array of length `>= author.count`
#[no_mangle]
pub unsafe extern "C" fn AMloadAttested(
    src: *const u8,
    count: usize,
    author: AMbyteSpan,
) -> *mut AMresult {
    let data = std::slice::from_raw_parts(src, count);
    match am::LoadOptions::new().attested(to_author(&author)) {
        Ok(options) => to_result(am::AutoCommit::load_with_options(data, options)),
        Err(e) => AMresult::error(&e.to_string()).into(),
    }
}

/// \memberof AMdoc
/// \brief Gets the change hashes of the locally committed changes awaiting
///        a signature from the document's attested author, in request order.
///
/// The domain-separated message to sign for each hash is produced by
/// `AMsigningMessage()`.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \return A pointer to an `AMresult` struct with `AM_VAL_TYPE_CHANGE_HASH`
///         items, or an error if the document is not attested.
/// \pre \p doc `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
#[no_mangle]
pub unsafe extern "C" fn AMsigningRequests(doc: *mut AMdoc) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    match doc.signing_requests() {
        Ok(requests) => AMresult::items(
            requests
                .iter()
                .map(|request| request.hash().into())
                .collect(),
        )
        .into(),
        Err(e) => AMresult::error(&e.to_string()).into(),
    }
}

/// \memberof AMdoc
/// \brief Verifies and inserts externally produced signatures for applied
///        changes, then runs one publication pass.
///
/// \param[in] doc A pointer to an `AMdoc` struct.
/// \param[in] hashes A pointer to an `AMitems` struct with
///                   `AM_VAL_TYPE_CHANGE_HASH` items.
/// \param[in] signatures A pointer to an `AMitems` struct with
///                      `AM_VAL_TYPE_BYTES` items of 64-byte Ed25519
///                      signatures, positionally matched to \p hashes.
/// \return A pointer to an `AMresult` struct with
///         `AM_VAL_TYPE_SIGNATURE_OUTCOME` items, one per input pair.
/// \pre \p doc `!= NULL`
/// \pre \p hashes `!= NULL`
/// \pre \p signatures `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// doc must be a valid pointer to an AMdoc
/// hashes must be a valid pointer to an AMitems
/// signatures must be a valid pointer to an AMitems
#[no_mangle]
pub unsafe extern "C" fn AMinsertSignatures(
    doc: *mut AMdoc,
    hashes: *const AMitems,
    signatures: *const AMitems,
) -> *mut AMresult {
    let doc = to_doc_mut!(doc);
    let hashes = match hashes.as_ref() {
        Some(hashes) => match Vec::<am::ChangeHash>::try_from(hashes) {
            Ok(hashes) => hashes,
            Err(e) => return AMresult::error(&e.to_string()).into(),
        },
        None => return AMresult::error("Invalid `AMitems*`").into(),
    };
    let signatures = match signatures.as_ref() {
        Some(signatures) => {
            let mut ed25519_signatures = Vec::with_capacity(signatures.as_ref().len());
            for item in signatures.as_ref().iter() {
                let bytes = match <&am::ScalarValue>::try_from(item) {
                    Ok(am::ScalarValue::Bytes(bytes)) => bytes.clone(),
                    Ok(_) => {
                        return AMresult::error("Invalid signature item type").into();
                    }
                    Err(e) => return AMresult::error(&e.to_string()).into(),
                };
                match <[u8; 64]>::try_from(bytes) {
                    Ok(bytes) => ed25519_signatures
                        .push(am::signature::ed25519::Signature::from_bytes(bytes)),
                    Err(_) => return AMresult::error("Signature must be 64 bytes").into(),
                }
            }
            ed25519_signatures
        }
        None => return AMresult::error("Invalid `AMitems*`").into(),
    };
    if hashes.len() != signatures.len() {
        return AMresult::error("`hashes` and `signatures` differ in length").into();
    }
    match doc.insert_signatures(hashes.into_iter().zip(signatures)) {
        am::SignatureBatchOutcome::Completed { insertions } => AMresult::items(
            insertions
                .into_iter()
                .map(|outcome| {
                    AMitem::from(Value::SignatureOutcome(AMsignatureOutcome::new(outcome)))
                })
                .collect(),
        )
        .into(),
        am::SignatureBatchOutcome::Rejected { error } => AMresult::error(&error.to_string()).into(),
        am::SignatureBatchOutcome::PublicationFailed { error, .. } => AMresult::error(&format!(
            "signatures inserted but publication failed: {error}"
        ))
        .into(),
    }
}

/// \memberof AMdoc
/// \brief Generates a random 32-byte Ed25519 secret key for attestation.
///
/// The corresponding public key, used as the author identity of an attested
/// document, is derived with `AMattestationAuthor()`.
///
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_BYTES` item
///         of 32 bytes.
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
#[no_mangle]
pub unsafe extern "C" fn AMattestationKeygen() -> *mut AMresult {
    let mut secret = [0u8; 32];
    match getrandom::fill(&mut secret) {
        Ok(()) => AMresult::item(am::Value::bytes(secret.to_vec()).into()).into(),
        Err(e) => AMresult::error(&e.to_string()).into(),
    }
}

/// \memberof AMdoc
/// \brief Derives the 32-byte Ed25519 public key of a secret key, for use as
///        the author identity of an attested document.
///
/// \param[in] secret The 32-byte secret key as an `AMbyteSpan` struct.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_BYTES` item
///         of 32 bytes.
/// \pre \p secret must be a byte array of length `>= secret.count`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// secret must be a byte array of length `>= secret.count`
#[no_mangle]
pub unsafe extern "C" fn AMattestationAuthor(secret: AMbyteSpan) -> *mut AMresult {
    let secret = match to_fixed_bytes::<32>(&secret, "Secret key") {
        Ok(secret) => secret,
        Err(e) => return AMresult::error(&e).into(),
    };
    let key = ed25519_dalek::SigningKey::from_bytes(&secret);
    AMresult::item(am::Value::bytes(key.verifying_key().to_bytes().to_vec()).into()).into()
}

/// \memberof AMdoc
/// \brief Signs a message with an Ed25519 secret key.
///
/// \param[in] message The message bytes as an `AMbyteSpan` struct, typically
///                    produced by `AMsigningMessage()`.
/// \param[in] secret The 32-byte secret key as an `AMbyteSpan` struct.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_BYTES` item
///         of 64 bytes.
/// \pre \p message must be a byte array of length `>= message.count`
/// \pre \p secret must be a byte array of length `>= secret.count`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// message must be a byte array of length `>= message.count`
/// secret must be a byte array of length `>= secret.count`
#[no_mangle]
pub unsafe extern "C" fn AMattestationSign(
    message: AMbyteSpan,
    secret: AMbyteSpan,
) -> *mut AMresult {
    use ed25519_dalek::Signer;

    let secret = match to_fixed_bytes::<32>(&secret, "Secret key") {
        Ok(secret) => secret,
        Err(e) => return AMresult::error(&e).into(),
    };
    let key = ed25519_dalek::SigningKey::from_bytes(&secret);
    let signature = key.sign(&Vec::<u8>::from(&message));
    AMresult::item(am::Value::bytes(signature.to_bytes().to_vec()).into()).into()
}

/// \memberof AMdoc
/// \brief Gets the domain-separated message to sign for a change hash.
///
/// The message is the ASCII prefix `automerge-change-signature-v1` followed
/// by the 32 raw hash bytes, for 61 bytes total.
///
/// \param[in] hash The 32-byte change hash as an `AMbyteSpan` struct.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_BYTES` item
///         of 61 bytes.
/// \pre \p hash must be a byte array of length `>= hash.count`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// hash must be a byte array of length `>= hash.count`
#[no_mangle]
pub unsafe extern "C" fn AMsigningMessage(hash: AMbyteSpan) -> *mut AMresult {
    let hash = match to_fixed_bytes::<32>(&hash, "Change hash") {
        Ok(hash) => hash,
        Err(e) => return AMresult::error(&e).into(),
    };
    let message = am::signing_message(&am::ChangeHash(hash));
    AMresult::item(am::Value::bytes(message.to_vec()).into()).into()
}

/// \memberof AMdoc
/// \brief Verifies an Ed25519 signature over the domain-separated signing
///        message of a change hash.
///
/// \param[in] author The 32-byte Ed25519 public key as an `AMbyteSpan`
///                   struct.
/// \param[in] hash The 32-byte change hash as an `AMbyteSpan` struct.
/// \param[in] signature The 64-byte signature as an `AMbyteSpan` struct.
/// \return A pointer to an `AMresult` struct with an `AM_VAL_TYPE_BOOL` item.
/// \pre \p author must be a byte array of length `>= author.count`
/// \pre \p hash must be a byte array of length `>= hash.count`
/// \pre \p signature must be a byte array of length `>= signature.count`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// author must be a byte array of length `>= author.count`
/// hash must be a byte array of length `>= hash.count`
/// signature must be a byte array of length `>= signature.count`
#[no_mangle]
pub unsafe extern "C" fn AMverifySignature(
    author: AMbyteSpan,
    hash: AMbyteSpan,
    signature: AMbyteSpan,
) -> *mut AMresult {
    use std::borrow::Cow;

    let hash = match to_fixed_bytes::<32>(&hash, "Change hash") {
        Ok(hash) => hash,
        Err(e) => return AMresult::error(&e).into(),
    };
    let signature = match to_fixed_bytes::<64>(&signature, "Signature") {
        Ok(signature) => signature,
        Err(e) => return AMresult::error(&e).into(),
    };
    let signature =
        am::Signature::ed25519(am::signature::ed25519::Signature::from_bytes(signature));
    let valid = matches!(
        am::verify_signature(&to_author(&author), &am::ChangeHash(hash), &signature, None),
        am::Verification::Valid
    );
    AMresult::item(am::Value::Scalar(Cow::Owned(am::ScalarValue::Boolean(valid))).into()).into()
}

/// \memberof AMsignatureOutcome
/// \brief Gets the change hash a signature outcome targeted.
///
/// \param[in] outcome A pointer to an `AMsignatureOutcome` struct.
/// \return A pointer to an `AMresult` struct with an
///         `AM_VAL_TYPE_CHANGE_HASH` item.
/// \pre \p outcome `!= NULL`
/// \warning The returned `AMresult` struct pointer must be passed to
///          `AMresultFree()` in order to avoid a memory leak.
/// \internal
///
/// # Safety
/// outcome must be a valid pointer to an AMsignatureOutcome
#[no_mangle]
pub unsafe extern "C" fn AMsignatureOutcomeHash(
    outcome: *const AMsignatureOutcome,
) -> *mut AMresult {
    match outcome.as_ref() {
        Some(outcome) => to_result(outcome.as_ref().hash),
        None => AMresult::error("Invalid `AMsignatureOutcome*`").into(),
    }
}

/// \memberof AMsignatureOutcome
/// \brief Gets the status of a signature outcome.
///
/// \param[in] outcome A pointer to an `AMsignatureOutcome` struct.
/// \return An `AMsignatureInsertStatus` enum tag.
/// \pre \p outcome `!= NULL`
/// \internal
///
/// # Safety
/// outcome must be a valid pointer to an AMsignatureOutcome
#[no_mangle]
pub unsafe extern "C" fn AMsignatureOutcomeStatus(
    outcome: *const AMsignatureOutcome,
) -> AMsignatureInsertStatus {
    match outcome.as_ref() {
        Some(outcome) => match &outcome.as_ref().result {
            Ok(am::signature::Insert::Stored) => AMsignatureInsertStatus::Stored,
            Ok(am::signature::Insert::Duplicate) => AMsignatureInsertStatus::Duplicate,
            Ok(am::signature::Insert::DroppedOverflow) => AMsignatureInsertStatus::DroppedOverflow,
            Err(_) => AMsignatureInsertStatus::Failed,
        },
        None => Default::default(),
    }
}

/// \memberof AMsignatureOutcome
/// \brief Gets the error message of a failed signature outcome.
///
/// \param[in] outcome A pointer to an `AMsignatureOutcome` struct.
/// \return A UTF-8 string view as an `AMbyteSpan` struct, empty when the
///         outcome did not fail.
/// \pre \p outcome `!= NULL`
/// \internal
///
/// # Safety
/// outcome must be a valid pointer to an AMsignatureOutcome
#[no_mangle]
pub unsafe extern "C" fn AMsignatureOutcomeError(outcome: *const AMsignatureOutcome) -> AMbyteSpan {
    match outcome.as_ref() {
        Some(outcome) => outcome.error_message(),
        None => Default::default(),
    }
}
