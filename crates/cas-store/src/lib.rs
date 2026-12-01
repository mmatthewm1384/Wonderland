use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::fmt;
use std::fs;
use std::io;
use std::path::{Path, PathBuf};

pub const EPHEMERAL_TTL_MINUTES: u64 = 1440;
pub const EPHEMERAL_TTL_SECS: u64 = EPHEMERAL_TTL_MINUTES * 60;

#[derive(Debug)]
pub enum CasError {
    Io(io::Error),
    Json(serde_json::Error),
    DigestMismatch { expected: String, actual: String },
    NotFound(String),
    Expired { digest_sha256: String, age_secs: u64, ttl_secs: u64 },
}

impl fmt::Display for CasError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            CasError::Io(err) => write!(f, "cas io error: {err}"),
            CasError::Json(err) => write!(f, "cas json error: {err}"),
            CasError::DigestMismatch { expected, actual } => {
                write!(f, "sha256 mismatch: expected {expected}, got {actual}")
            }
            CasError::NotFound(digest) => write!(f, "cas object not found: {digest}"),
            CasError::Expired {
                digest_sha256,
                age_secs,
                ttl_secs,
            } => write!(
                f,
                "cas object {digest_sha256} expired: age {age_secs}s >= ttl {ttl_secs}s"
            ),
        }
    }
}

impl std::error::Error for CasError {}

impl From<io::Error> for CasError {
    fn from(err: io::Error) -> Self {
        CasError::Io(err)
    }
}

impl From<serde_json::Error> for CasError {
    fn from(err: serde_json::Error) -> Self {
        CasError::Json(err)
    }
}

#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq, Eq)]
pub enum RetentionPolicy {
    Ephemeral { ttl_secs: u64 },
    Persistent,
}

impl RetentionPolicy {
    pub fn ephemeral_1440m() -> Self {
        RetentionPolicy::Ephemeral {
            ttl_secs: EPHEMERAL_TTL_SECS,
        }
    }

    pub fn is_expired(&self, created_at_epoch_secs: u64, now_epoch_secs: u64) -> bool {
        match self {
            RetentionPolicy::Persistent => false,
            RetentionPolicy::Ephemeral { ttl_secs } => {
                let age = now_epoch_secs.saturating_sub(created_at_epoch_secs);
                age >= *ttl_secs
            }
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ObjectEnvelope {
    pub digest_sha256: String,
    pub media_type: String,
    pub byte_len: usize,
    pub payload_hex: String,
    pub created_at_epoch_secs: u64,
    pub retention: RetentionPolicy,
}

impl ObjectEnvelope {
    pub fn from_bytes(
        media_type: impl Into<String>,
        payload: &[u8],
        created_at_epoch_secs: u64,
        retention: RetentionPolicy,
    ) -> Self {
        let mut hasher = Sha256::new();
        hasher.update(payload);
        let digest_sha256 = hex::encode(hasher.finalize());
        Self {
            digest_sha256,
            media_type: media_type.into(),
            byte_len: payload.len(),
            payload_hex: hex::encode(payload),
            created_at_epoch_secs,
            retention,
        }
    }

    pub fn decode_payload(&self) -> Result<Vec<u8>, CasError> {
        let bytes = hex::decode(&self.payload_hex).map_err(|e| {
            CasError::Io(io::Error::new(io::ErrorKind::InvalidData, e.to_string()))
        })?;
        let mut hasher = Sha256::new();
        hasher.update(&bytes);
        let actual = hex::encode(hasher.finalize());
        if actual != self.digest_sha256 {
            return Err(CasError::DigestMismatch {
                expected: self.digest_sha256.clone(),
                actual,
            });
        }
        Ok(bytes)
    }

    pub fn is_expired_at(&self, now_epoch_secs: u64) -> bool {
        self.retention
            .is_expired(self.created_at_epoch_secs, now_epoch_secs)
    }
}

pub struct CasStore {
    root: PathBuf,
}

impl CasStore {
    pub fn open(root: impl AsRef<Path>) -> Result<Self, CasError> {
        let root = root.as_ref().to_path_buf();
        fs::create_dir_all(&root)?;
        Ok(Self { root })
    }

    fn object_path(&self, digest_sha256: &str) -> PathBuf {
        let prefix = &digest_sha256[..2.min(digest_sha256.len())];
        self.root.join(prefix).join(format!("{digest_sha256}.json"))
    }

    pub fn put(
        &self,
        media_type: impl Into<String>,
        payload: &[u8],
        created_at_epoch_secs: u64,
        retention: RetentionPolicy,
    ) -> Result<ObjectEnvelope, CasError> {
        let envelope =
            ObjectEnvelope::from_bytes(media_type, payload, created_at_epoch_secs, retention);
        let target = self.object_path(&envelope.digest_sha256);
        if let Some(parent) = target.parent() {
            fs::create_dir_all(parent)?;
        }
        if !target.exists() {
            let serialized = serde_json::to_vec_pretty(&envelope)?;
            fs::write(&target, serialized)?;
        }
        Ok(envelope)
    }

    pub fn get_at(&self, digest_sha256: &str, now_epoch_secs: u64) -> Result<ObjectEnvelope, CasError> {
        let target = self.object_path(digest_sha256);
        if !target.exists() {
            return Err(CasError::NotFound(digest_sha256.to_string()));
        }
        let raw = fs::read(&target)?;
        let envelope: ObjectEnvelope = serde_json::from_slice(&raw)?;
        let _ = envelope.decode_payload()?;
        if envelope.is_expired_at(now_epoch_secs) {
            let age_secs = now_epoch_secs.saturating_sub(envelope.created_at_epoch_secs);
            let ttl_secs = match envelope.retention {
                RetentionPolicy::Ephemeral { ttl_secs } => ttl_secs,
                RetentionPolicy::Persistent => EPHEMERAL_TTL_SECS,
            };
            return Err(CasError::Expired {
                digest_sha256: envelope.digest_sha256.clone(),
                age_secs,
                ttl_secs,
            });
        }
        Ok(envelope)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn temp_cas_dir(tag: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        std::env::temp_dir().join(format!("wl-cas-store-{tag}-{nanos}"))
    }

    #[test]
    fn put_and_get_before_1440m_ttl_succeeds() {
        let dir = temp_cas_dir("fresh");
        let store = CasStore::open(&dir).expect("open store");
        let created = 1_700_000_000_u64;
        let env = store
            .put(
                "text/plain",
                b"scratch-gem",
                created,
                RetentionPolicy::ephemeral_1440m(),
            )
            .expect("put ephemeral object");

        let fetched = store
            .get_at(&env.digest_sha256, created + EPHEMERAL_TTL_SECS - 1)
            .expect("should still be valid 1s before 1440m");
        assert_eq!(fetched.decode_payload().expect("decode"), b"scratch-gem");
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn get_at_or_after_1440m_ttl_returns_expired() {
        let dir = temp_cas_dir("expired");
        let store = CasStore::open(&dir).expect("open store");
        let created = 1_700_000_000_u64;
        let env = store
            .put(
                "text/plain",
                b"ephemeral-item",
                created,
                RetentionPolicy::ephemeral_1440m(),
            )
            .expect("put ephemeral object");

        let err = store
            .get_at(&env.digest_sha256, created + EPHEMERAL_TTL_SECS)
            .expect_err("should expire at exactly 1440 minutes (86400s)");
        assert!(matches!(err, CasError::Expired { .. }));
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn persistent_object_survives_past_1440m() {
        let dir = temp_cas_dir("persistent");
        let store = CasStore::open(&dir).expect("open store");
        let created = 1_700_000_000_u64;
        let env = store
            .put(
                "application/json",
                b"{\"gem\":true}",
                created,
                RetentionPolicy::Persistent,
            )
            .expect("put persistent object");

        let fetched = store
            .get_at(&env.digest_sha256, created + (EPHEMERAL_TTL_SECS * 10))
            .expect("persistent object should not expire at 1440m");
        assert_eq!(fetched.digest_sha256, env.digest_sha256);
        let _ = fs::remove_dir_all(&dir);
    }
}
