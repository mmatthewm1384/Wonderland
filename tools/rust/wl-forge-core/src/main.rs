use serde::Deserialize;
use std::collections::BTreeMap;
use std::env;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::ExitCode;

const ACTIVE_SEED_IMAGE: &str = "golden-debian-trixie-0.1.4.img";
const ACTIVE_SEED_SHA256: &str =
    "1a77f249432aecda9317e152f463333c7c67dd4fc9de34e5da529f6434bb6efe";

#[derive(Debug, Deserialize)]
struct WorkspaceMeta {
    branch: String,
    commit: String,
    main_pinned_to: String,
}

#[derive(Debug, Deserialize)]
struct SeedBaseline {
    image: String,
    sha256: String,
    status: String,
}

#[derive(Debug, Deserialize)]
struct ArtifactEntry {
    path: String,
    sha256: String,
    bytes: u64,
}

#[derive(Debug, Deserialize)]
struct EpistemicClaim {
    id: String,
    status: String,
    summary: String,
    #[allow(dead_code)]
    evidence: Option<String>,
}

#[derive(Debug, Deserialize)]
struct ReleaseReceipt {
    schema_version: String,
    edition: String,
    workspace: WorkspaceMeta,
    seed_baseline: SeedBaseline,
    bundle_sums_file: String,
    artifacts: Vec<ArtifactEntry>,
    epistemic_claims: Vec<EpistemicClaim>,
}

fn sha256_hex(bytes: &[u8]) -> String {
    // Minimal portable SHA-256 implementation (FIPS 180-4).
    const K: [u32; 64] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ];
    let mut h: [u32; 8] = [
        0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
        0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
    ];
    let bit_len = (bytes.len() as u64) * 8;
    let mut msg = bytes.to_vec();
    msg.push(0x80);
    while (msg.len() % 64) != 56 {
        msg.push(0x00);
    }
    msg.extend_from_slice(&bit_len.to_be_bytes());

    for chunk in msg.chunks_exact(64) {
        let mut w = [0u32; 64];
        for i in 0..16 {
            w[i] = u32::from_be_bytes(chunk[i * 4..(i + 1) * 4].try_into().unwrap());
        }
        for i in 16..64 {
            let s0 = w[i - 15].rotate_right(7) ^ w[i - 15].rotate_right(18) ^ (w[i - 15] >> 3);
            let s1 = w[i - 2].rotate_right(17) ^ w[i - 2].rotate_right(19) ^ (w[i - 2] >> 10);
            w[i] = w[i - 16]
                .wrapping_add(s0)
                .wrapping_add(w[i - 7])
                .wrapping_add(s1);
        }
        let [mut a, mut b, mut c, mut d, mut e, mut f, mut g, mut h0] = h;
        for i in 0..64 {
            let s1 = e.rotate_right(6) ^ e.rotate_right(11) ^ e.rotate_right(25);
            let ch = (e & f) ^ ((!e) & g);
            let temp1 = h0
                .wrapping_add(s1)
                .wrapping_add(ch)
                .wrapping_add(K[i])
                .wrapping_add(w[i]);
            let s0 = a.rotate_right(2) ^ a.rotate_right(13) ^ a.rotate_right(22);
            let maj = (a & b) ^ (a & c) ^ (b & c);
            let temp2 = s0.wrapping_add(maj);
            h0 = g;
            g = f;
            f = e;
            e = d.wrapping_add(temp1);
            d = c;
            c = b;
            b = a;
            a = temp1.wrapping_add(temp2);
        }
        h[0] = h[0].wrapping_add(a);
        h[1] = h[1].wrapping_add(b);
        h[2] = h[2].wrapping_add(c);
        h[3] = h[3].wrapping_add(d);
        h[4] = h[4].wrapping_add(e);
        h[5] = h[5].wrapping_add(f);
        h[6] = h[6].wrapping_add(g);
        h[7] = h[7].wrapping_add(h0);
    }

    let mut out = String::with_capacity(64);
    for word in h {
        out.push_str(&format!("{word:08x}"));
    }
    out
}

fn parse_sha256sums(sums_path: &Path) -> Result<BTreeMap<String, String>, String> {
    let raw = fs::read_to_string(sums_path)
        .map_err(|e| format!("failed to read SHA256SUMS {}: {e}", sums_path.display()))?;
    let mut map = BTreeMap::new();
    for (idx, line) in raw.lines().enumerate() {
        let trimmed = line.trim();
        if trimmed.is_empty() || trimmed.starts_with('#') {
            continue;
        }
        let parts: Vec<&str> = trimmed.split_whitespace().collect();
        if parts.len() < 2 {
            return Err(format!("malformed SHA256SUMS line {}", idx + 1));
        }
        map.insert(parts[1].to_string(), parts[0].to_lowercase());
    }
    Ok(map)
}

fn verify(root: &Path, receipt_path: &Path) -> Result<(), String> {
    let receipt_raw = fs::read_to_string(receipt_path)
        .map_err(|e| format!("failed to read receipt {}: {e}", receipt_path.display()))?;
    let receipt: ReleaseReceipt = serde_json::from_str(&receipt_raw)
        .map_err(|e| format!("invalid release-receipt.json: {e}"))?;

    if receipt.schema_version != "1.0.0" {
        return Err(format!("unsupported schema_version: {}", receipt.schema_version));
    }
    if receipt.seed_baseline.image != ACTIVE_SEED_IMAGE {
        return Err(format!(
            "stale seed image {} (expected {ACTIVE_SEED_IMAGE})",
            receipt.seed_baseline.image
        ));
    }
    if receipt.seed_baseline.sha256.to_lowercase() != ACTIVE_SEED_SHA256 {
        return Err(format!(
            "seed sha256 mismatch: got {}",
            receipt.seed_baseline.sha256
        ));
    }
    for status in [
        receipt.seed_baseline.status.as_str(),
    ] {
        if !matches!(status, "KNOWN" | "INFERRED" | "PROPOSED" | "UNKNOWN") {
            return Err(format!("invalid epistemic status: {status}"));
        }
    }

    let sums_path = root.join(&receipt.bundle_sums_file);
    let sums = parse_sha256sums(&sums_path)?;

    for art in &receipt.artifacts {
        let art_path = root.join(&art.path);
        let bytes = fs::read(&art_path)
            .map_err(|e| format!("missing artifact {}: {e}", art_path.display()))?;
        if bytes.len() as u64 != art.bytes {
            return Err(format!(
                "size mismatch for {}: expected {} actual {}",
                art.path,
                art.bytes,
                bytes.len()
            ));
        }
        let actual_hash = sha256_hex(&bytes);
        if actual_hash != art.sha256.to_lowercase() {
            return Err(format!(
                "receipt digest mismatch for {}: expected {} actual {}",
                art.path, art.sha256, actual_hash
            ));
        }
        let base_name = Path::new(&art.path)
            .file_name()
            .and_then(|s| s.to_str())
            .unwrap_or(&art.path);
        match sums.get(base_name).or_else(|| sums.get(&art.path)) {
            Some(expected_sum) if expected_sum == &actual_hash => {}
            Some(expected_sum) => {
                return Err(format!(
                    "SHA256SUMS mismatch for {base_name}: sums={expected_sum} actual={actual_hash}"
                ));
            }
            None => {
                return Err(format!("artifact {base_name} missing from {}", sums_path.display()));
            }
        }
    }

    for claim in &receipt.epistemic_claims {
        if !matches!(claim.status.as_str(), "KNOWN" | "INFERRED" | "PROPOSED" | "UNKNOWN") {
            return Err(format!("claim {} has invalid status {}", claim.id, claim.status));
        }
        if claim.id == "virtio_vsock_active_rtt" && claim.status != "UNKNOWN" {
            return Err(format!(
                "guardrail violation: {} must remain UNKNOWN until live probe exists",
                claim.id
            ));
        }
        let _ = &claim.summary;
    }

    println!(
        "OK: edition={} branch={} commit={} main_pinned={} artifacts={}",
        receipt.edition,
        receipt.workspace.branch,
        receipt.workspace.commit,
        receipt.workspace.main_pinned_to,
        receipt.artifacts.len()
    );
    Ok(())
}

fn main() -> ExitCode {
    let mut args = env::args().skip(1);
    let mut root = PathBuf::from("/private/tmp/wonderland-7ch-rebuild");
    let mut receipt = PathBuf::from("release-receipt.json");

    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--root" => {
                if let Some(v) = args.next() {
                    root = PathBuf::from(v);
                }
            }
            "--receipt" => {
                if let Some(v) = args.next() {
                    receipt = PathBuf::from(v);
                }
            }
            _ => {
                eprintln!("usage: wl-forge-core [--root <dir>] [--receipt <path>]");
                return ExitCode::from(2);
            }
        }
    }

    let receipt_path = if receipt.is_absolute() {
        receipt
    } else {
        root.join(receipt)
    };

    match verify(&root, &receipt_path) {
        Ok(()) => ExitCode::SUCCESS,
        Err(err) => {
            eprintln!("FAIL: {err}");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    #[test]
    fn sha256_fips_180_4_vectors() {
        assert_eq!(
            sha256_hex(b""),
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        );
        assert_eq!(
            sha256_hex(b"abc"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
        // Exact 55-byte / 56-byte / 64-byte padding boundary coverage.
        assert_eq!(
            sha256_hex(b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"),
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
        );
        assert_eq!(
            sha256_hex(&vec![b'a'; 64]),
            "ffe054fe7ae0cb6dc65c3af9b61d5209f439851db43d0ba5997337df154668eb"
        );
    }

    #[test]
    fn active_seed_constant_is_64_hex_chars() {
        assert_eq!(ACTIVE_SEED_IMAGE, "golden-debian-trixie-0.1.4.img");
        assert_eq!(ACTIVE_SEED_SHA256.len(), 64);
        assert!(ACTIVE_SEED_SHA256.chars().all(|c| c.is_ascii_hexdigit()));
    }

    #[test]
    fn parse_sha256sums_skips_comments_and_blanks() {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_nanos();
        let tmp = env::temp_dir().join(format!("wl-forge-sums-{nanos}.txt"));
        let sample = "\n# comment\n1a77f249432aecda9317e152f463333c7c67dd4fc9de34e5da529f6434bb6efe  golden-debian-trixie-0.1.4.img\n";
        fs::write(&tmp, sample).unwrap();

        let parsed = parse_sha256sums(&tmp).unwrap();
        let _ = fs::remove_file(&tmp);

        assert_eq!(
            parsed.get("golden-debian-trixie-0.1.4.img").map(String::as_str),
            Some(ACTIVE_SEED_SHA256)
        );
    }
}
