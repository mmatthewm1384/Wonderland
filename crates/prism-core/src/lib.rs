use cas_store::{CasStore, ObjectEnvelope, RetentionPolicy, EPHEMERAL_TTL_SECS};
use crystal_ledger::{CrystalLedger, GemRecord, LedgerError};
use std::fmt;

#[derive(Debug)]
pub enum PrismError {
    Ledger(LedgerError),
    EphemeralTtlExceeded {
        gem_id: String,
        age_secs: u64,
        ttl_secs: u64,
    },
}

impl fmt::Display for PrismError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            PrismError::Ledger(err) => write!(f, "prism ledger error: {err}"),
            PrismError::EphemeralTtlExceeded {
                gem_id,
                age_secs,
                ttl_secs,
            } => write!(
                f,
                "prism rejected gem {gem_id}: age {age_secs}s exceeds 1440m ttl ({ttl_secs}s)"
            ),
        }
    }
}

impl std::error::Error for PrismError {}

impl From<LedgerError> for PrismError {
    fn from(err: LedgerError) -> Self {
        PrismError::Ledger(err)
    }
}

pub struct PrismEngine {
    ledger: CrystalLedger,
}

impl PrismEngine {
    pub fn new(ledger: CrystalLedger) -> Self {
        Self { ledger }
    }

    #[allow(clippy::too_many_arguments)]
    pub fn ingest_artifact_at(
        &self,
        gem_id: impl Into<String>,
        kind: impl Into<String>,
        source_label: impl Into<String>,
        media_type: impl Into<String>,
        payload: &[u8],
        created_at_epoch_secs: u64,
        now_epoch_secs: u64,
        retention: RetentionPolicy,
    ) -> Result<(GemRecord, ObjectEnvelope), PrismError> {
        let gem_id_str = gem_id.into();
        let media_type_str = media_type.into();

        if retention.is_expired(created_at_epoch_secs, now_epoch_secs) {
            let age_secs = now_epoch_secs.saturating_sub(created_at_epoch_secs);
            let ttl_secs = match retention {
                RetentionPolicy::Ephemeral { ttl_secs } => ttl_secs,
                RetentionPolicy::Persistent => EPHEMERAL_TTL_SECS,
            };
            return Err(PrismError::EphemeralTtlExceeded {
                gem_id: gem_id_str,
                age_secs,
                ttl_secs,
            });
        }

        let _envelope = ObjectEnvelope::from_bytes(
            media_type_str.clone(),
            payload,
            created_at_epoch_secs,
            retention,
        );
        let (record, mut envelope) = self.ledger.record_gem(
            gem_id_str,
            kind,
            source_label,
            media_type_str,
            payload,
        )?;
        envelope.created_at_epoch_secs = created_at_epoch_secs;
        envelope.retention = retention;
        Ok((record, envelope))
    }

    pub fn inspect_cas_at(
        cas: &CasStore,
        digest_sha256: &str,
        now_epoch_secs: u64,
    ) -> Result<ObjectEnvelope, PrismError> {
        cas.get_at(digest_sha256, now_epoch_secs)
            .map_err(|e| PrismError::Ledger(LedgerError::Cas(e)))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::path::PathBuf;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn temp_workspace_dir(tag: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        std::env::temp_dir().join(format!("wl-prism-core-{tag}-{nanos}"))
    }

    #[test]
    fn ingest_ephemeral_within_1440m_succeeds() {
        let base = temp_workspace_dir("ok");
        let ledger = CrystalLedger::open(base.join("ledger"), base.join("cas")).expect("open ledger");
        let engine = PrismEngine::new(ledger);
        let created = 1_700_000_000_u64;

        let (rec, env) = engine
            .ingest_artifact_at(
                "gem-001",
                "scratch",
                "staging",
                "text/plain",
                b"active-scratch",
                created,
                created + 600,
                RetentionPolicy::ephemeral_1440m(),
            )
            .expect("ingest within 1440m");

        assert_eq!(rec.gem_id, "gem-001");
        assert_eq!(env.retention, RetentionPolicy::ephemeral_1440m());
        let _ = std::fs::remove_dir_all(&base);
    }

    #[test]
    fn ingest_ephemeral_at_1440m_rejected() {
        let base = temp_workspace_dir("ttl-exp");
        let ledger = CrystalLedger::open(base.join("ledger"), base.join("cas")).expect("open ledger");
        let engine = PrismEngine::new(ledger);
        let created = 1_700_000_000_u64;

        let err = engine
            .ingest_artifact_at(
                "gem-002",
                "scratch",
                "staging",
                "text/plain",
                b"stale-scratch",
                created,
                created + EPHEMERAL_TTL_SECS,
                RetentionPolicy::ephemeral_1440m(),
            )
            .expect_err("reject once age reaches 1440m");

        assert!(matches!(err, PrismError::EphemeralTtlExceeded { .. }));
        let _ = std::fs::remove_dir_all(&base);
    }
}
