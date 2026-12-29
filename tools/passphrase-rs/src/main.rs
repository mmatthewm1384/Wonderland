// /Users/Wonderland/wonderland/tools/passphrase-rs/src/main.rs
use rand::rngs::OsRng;
use rand::RngCore;
use sha2::{Digest, Sha256};
use std::env;
use std::fs;
use std::process;

fn exit_msg(code: i32, msg: &str) -> ! {
    eprintln!("{msg}");
    process::exit(code);
}

fn uniform_below(rng: &mut OsRng, upper: usize) -> usize {
    let upper_u64 = upper as u64;
    let limit = (u64::MAX / upper_u64) * upper_u64;
    loop {
        let v = rng.next_u64();
        if v < limit {
            return (v % upper_u64) as usize;
        }
    }
}

fn main() {
    let mut wordlist_path = String::new();
    let mut sha_path: Option<String> = None;
    let mut words_count: usize = 6;
    let mut count: usize = 1;
    let mut sep = "-".to_string();
    let mut json_out = false;

    let mut args = env::args().skip(1);
    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--wordlist" => wordlist_path = args.next().unwrap_or_default(),
            "--sha256" => sha_path = Some(args.next().unwrap_or_default()),
            "--words" => words_count = args.next().unwrap_or_default().parse().unwrap_or(0),
            "--count" => count = args.next().unwrap_or_default().parse().unwrap_or(0),
            "--separator" => sep = args.next().unwrap_or_default(),
            "--json" => json_out = true,
            _ => exit_msg(2, &format!("unknown flag: {arg}")),
        }
    }

    if wordlist_path.is_empty() || words_count == 0 || count == 0 {
        exit_msg(2, "usage: wl-passphrase-rs --wordlist <path> [--sha256 <path>] [--words N] [--count N] [--separator S] [--json]");
    }

    let raw = fs::read(&wordlist_path).unwrap_or_else(|e| exit_msg(2, &format!("read error: {e}")));

    if let Some(sp) = sha_path {
        let expected_file = fs::read_to_string(&sp).unwrap_or_else(|e| exit_msg(2, &format!("sha256 read error: {e}")));
        let expected = expected_file.split_whitespace().next().unwrap_or("").to_lowercase();
        let mut hasher = Sha256::new();
        hasher.update(&raw);
        let actual = format!("{:x}", hasher.finalize());
        if actual != expected {
            exit_msg(3, &format!("sha256 mismatch: expected {expected}, got {actual}"));
        }
    }

    let text = String::from_utf8(raw).unwrap_or_else(|e| exit_msg(2, &format!("utf8 error: {e}")));
    let dict: Vec<&str> = text
        .lines()
        .filter_map(|line| line.split_whitespace().last())
        .collect();
    if dict.len() < 1024 {
        exit_msg(2, "wordlist too small");
    }

    let mut rng = OsRng;
    let mut phrases = Vec::with_capacity(count);
    for _ in 0..count {
        let mut picks = Vec::with_capacity(words_count);
        for _ in 0..words_count {
            let idx = uniform_below(&mut rng, dict.len());
            picks.push(dict[idx]);
        }
        phrases.push(picks.join(&sep));
    }

    let bits_per_word = (dict.len() as f64).log2();
    let entropy_estimate_bits = (words_count as f64) * bits_per_word;

    if json_out {
        let escaped: Vec<String> = phrases
            .iter()
            .map(|p| format!("\"{}\"", p.replace('\\', "\\\\").replace('"', "\\\"")))
            .collect();
        println!(
            "{{\"words\":{},\"count\":{},\"entropy_estimate_bits\":{:.1},\"passphrases\":[{}]}}",
            words_count,
            count,
            entropy_estimate_bits,
            escaped.join(",")
        );
    } else {
        for p in phrases {
            println!("{p}");
        }
    }
}
