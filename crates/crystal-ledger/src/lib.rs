use cas_store::{CasError, CasStore, ObjectEnvelope, RetentionPolicy};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::collections::HashMap;
use std::fmt;
use std::fs::{self, OpenOptions};
use std::io::{BufRead, BufReader, Write};
use std::path::{Path, PathBuf};

#[derive(Debug)]
pub enum LedgerError {
    Cas(CasError),
    Io(std::io::Error),
    Json(serde_json::Error),
    InvalidLineage {
        gem_id: String,
        reason: String,
    },
    ManifestMismatch {
        expected: String,
        actual: String,
    },
}

impl fmt::Display for LedgerError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            LedgerError::Cas(e) => write!(f, "ledger cas error: {e}"),
            LedgerError::Io(e) => write!(f, "ledger io error: {e}"),
            LedgerError::Json(e) => write!(f, "ledger json error: {e}"),
            LedgerError::InvalidLineage { gem_id, reason } => {
                write!(f, "invalid lineage for gem {gem_id}: {reason}")
            }
            LedgerError::ManifestMismatch { expected, actual } => {
                write!(
                    f,
                    "ledger manifest sha256 mismatch: expected {expected}, got {actual}"
                )
            }
        }
    }
}

impl std::error::Error for LedgerError {}

impl From<CasError> for LedgerError {
    fn from(e: CasError) -> Self {
        LedgerError::Cas(e)
    }
}

impl From<std::io::Error> for LedgerError {
    fn from(e: std::io::Error) -> Self {
        LedgerError::Io(e)
    }
}

impl From<serde_json::Error> for LedgerError {
    fn from(e: serde_json::Error) -> Self {
        LedgerError::Json(e)
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct GemRecord {
    pub gem_id: String,
    pub kind: String,
    pub digest_sha256: String,
    pub parent_digests: Vec<String>,
    pub merkle_root_sha256: String,
    pub source_label: String,
    pub created_at_epoch_secs: u64,
    pub retention: RetentionPolicy,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct LedgerManifest {
    pub record_count: usize,
    pub head_merkle_root_sha256: Option<String>,
    pub manifest_sha256: String,
}

pub fn compute_gem_merkle_root(
    gem_id: &str,
    kind: &str,
    payload_digest_sha256: &str,
    source_label: &str,
    created_at_epoch_secs: u64,
    parent_digests: &[String],
) -> String {
    let mut sorted_parents = parent_digests.to_vec();
    sorted_parents.sort();

    let mut hasher = Sha256::new();
    hasher.update(gem_id.as_bytes());
    hasher.update(b"|");
    hasher.update(kind.as_bytes());
    hasher.update(b"|");
    hasher.update(payload_digest_sha256.as_bytes());
    hasher.update(b"|");
    hasher.update(source_label.as_bytes());
    hasher.update(b"|");
    hasher.update(created_at_epoch_secs.to_string().as_bytes());
    for parent in &sorted_parents {
        hasher.update(b"|parent:");
        hasher.update(parent.as_bytes());
    }
    hex::encode(hasher.finalize())
}

pub struct CrystalLedger {
    log_path: PathBuf,
    cas: CasStore,
}

impl CrystalLedger {
    pub fn open(ledger_dir: impl AsRef<Path>, cas_dir: impl AsRef<Path>) -> Result<Self, LedgerError> {
        let dir = ledger_dir.as_ref().to_path_buf();
        fs::create_dir_all(&dir)?;
        let cas = CasStore::open(cas_dir)?;
        Ok(Self {
            log_path: dir.join("crystal-ledger.jsonl"),
            cas,
        })
    }

    pub fn record_gem(
        &self,
        gem_id: impl Into<String>,
        kind: impl Into<String>,
        source_label: impl Into<String>,
        media_type: impl Into<String>,
        payload: &[u8],
    ) -> Result<(GemRecord, ObjectEnvelope), LedgerError> {
        self.record_gem_with_lineage(
            gem_id,
            kind,
            source_label,
            media_type,
            payload,
            Vec::new(),
            0,
            RetentionPolicy::Persistent,
        )
    }

    #[allow(clippy::too_many_arguments)]
    pub fn record_gem_with_lineage(
        &self,
        gem_id: impl Into<String>,
        kind: impl Into<String>,
        source_label: impl Into<String>,
        media_type: impl Into<String>,
        payload: &[u8],
        parent_digests: Vec<String>,
        created_at_epoch_secs: u64,
        retention: RetentionPolicy,
    ) -> Result<(GemRecord, ObjectEnvelope), LedgerError> {
        let gem_id_str = gem_id.into();
        let kind_str = kind.into();
        let source_str = source_label.into();
        let envelope = self
            .cas
            .put(media_type, payload, created_at_epoch_secs, retention)?;
        let merkle_root_sha256 = compute_gem_merkle_root(
            &gem_id_str,
            &kind_str,
            &envelope.digest_sha256,
            &source_str,
            created_at_epoch_secs,
            &parent_digests,
        );

        let rec = GemRecord {
            gem_id: gem_id_str,
            kind: kind_str,
            digest_sha256: envelope.digest_sha256.clone(),
            parent_digests,
            merkle_root_sha256,
            source_label: source_str,
            created_at_epoch_secs,
            retention,
        };

        let mut file = OpenOptions::new()
            .create(true)
            .append(true)
            .open(&self.log_path)?;
        let line = serde_json::to_string(&rec)?;
        writeln!(file, "{line}")?;
        Ok((rec, envelope))
    }

    pub fn read_records(&self) -> Result<Vec<GemRecord>, LedgerError> {
        if !self.log_path.exists() {
            return Ok(Vec::new());
        }
        let file = fs::File::open(&self.log_path)?;
        let reader = BufReader::new(file);
        let mut records = Vec::new();
        for line_res in reader.lines() {
            let line = line_res?;
            if line.trim().is_empty() {
                continue;
            }
            let rec: GemRecord = serde_json::from_str(&line)?;
            records.push(rec);
        }
        Ok(records)
    }

    pub fn verify_lineage(&self) -> Result<usize, LedgerError> {
        let records = self.read_records()?;
        let mut known_roots: HashMap<String, ()> = HashMap::new();

        for rec in &records {
            let expected_root = compute_gem_merkle_root(
                &rec.gem_id,
                &rec.kind,
                &rec.digest_sha256,
                &rec.source_label,
                rec.created_at_epoch_secs,
                &rec.parent_digests,
            );
            if rec.merkle_root_sha256 != expected_root {
                return Err(LedgerError::InvalidLineage {
                    gem_id: rec.gem_id.clone(),
                    reason: format!(
                        "merkle root mismatch: expected {expected_root}, got {}",
                        rec.merkle_root_sha256
                    ),
                });
            }

            for parent_root in &rec.parent_digests {
                if !known_roots.contains_key(parent_root) {
                    return Err(LedgerError::InvalidLineage {
                        gem_id: rec.gem_id.clone(),
                        reason: format!("missing ancestor merkle root {parent_root}"),
                    });
                }
            }

            known_roots.insert(rec.merkle_root_sha256.clone(), ());
        }

        Ok(records.len())
    }

    pub fn build_manifest(&self) -> Result<LedgerManifest, LedgerError> {
        let records = self.read_records()?;
        let mut hasher = Sha256::new();
        for rec in &records {
            hasher.update(rec.merkle_root_sha256.as_bytes());
            hasher.update(b"\n");
        }
        let manifest_sha256 = hex::encode(hasher.finalize());
        let head_merkle_root_sha256 = records.last().map(|r| r.merkle_root_sha256.clone());
        Ok(LedgerManifest {
            record_count: records.len(),
            head_merkle_root_sha256,
            manifest_sha256,
        })
    }

    pub fn verify_manifest(&self, expected_manifest_sha256: &str) -> Result<LedgerManifest, LedgerError> {
        let manifest = self.build_manifest()?;
        if manifest.manifest_sha256 != expected_manifest_sha256 {
            return Err(LedgerError::ManifestMismatch {
                expected: expected_manifest_sha256.to_string(),
                actual: manifest.manifest_sha256,
            });
        }
        Ok(manifest)
    }

    pub fn log_path(&self) -> &Path {
        &self.log_path
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn temp_ledger_dir(tag: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        std::env::temp_dir().join(format!("wl-crystal-ledger-{tag}-{nanos}"))
    }

    #[test]
    fn lineage_and_manifest_verification_succeeds() {
        let base = temp_ledger_dir("lineage-ok");
        let ledger = CrystalLedger::open(base.join("ledger"), base.join("cas")).expect("open ledger");

        let (root_gem, _) = ledger
            .record_gem_with_lineage(
                "gem-root",
                "seed",
                "cli",
                "text/plain",
                b"root-gem",
                Vec::new(),
                1_700_000_000,
                RetentionPolicy::Persistent,
            )
            .expect("record root gem");

        let (_child_gem, _) = ledger
            .record_gem_with_lineage(
                "gem-child",
                "derivation",
                "prism",
                "text/plain",
                b"derived-gem",
                vec![root_gem.merkle_root_sha256.clone()],
                1_700_000_100,
                RetentionPolicy::ephemeral_1440m(),
            )
            .expect("record child gem");

        let verified_count = ledger.verify_lineage().expect("verify lineage");
        assert_eq!(verified_count, 2);

        let manifest = ledger.build_manifest().expect("build manifest");
        assert_eq!(manifest.record_count, 2);
        let checked = ledger
            .verify_manifest(&manifest.manifest_sha256)
            .expect("verify manifest");
        assert_eq!(checked.manifest_sha256, manifest.manifest_sha256);

        let _ = fs::remove_dir_all(&base);
    }

    #[test]
    fn missing_parent_root_fails_verify_lineage() {
        let base = temp_ledger_dir("lineage-bad");
        let ledger = CrystalLedger::open(base.join("ledger"), base.join("cas")).expect("open ledger");

        let _ = ledger
            .record_gem_with_lineage(
                "gem-orphan",
                "derivation",
                "prism",
                "text/plain",
                b"orphan-gem",
                vec!["0000000000000000000000000000000000000000000000000000000000000000".to_string()],
                1_700_000_200,
                RetentionPolicy::ephemeral_1440m(),
            )
            .expect("record orphan gem");

        let err = ledger
            .verify_lineage()
            .expect_err("missing ancestor root must fail verify_lineage");
        assert!(matches!(err, LedgerError::InvalidLineage { .. }));

        let _ = fs::remove_dir_all(&base);
    }
}
