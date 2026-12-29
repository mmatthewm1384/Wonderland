#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import math
import hashlib
import secrets
import sys
from pathlib import Path


def load_wordlist(path: Path, sha256_path: Path | None) -> list[str]:
    data = path.read_bytes()
    if sha256_path and sha256_path.exists():
        expected = sha256_path.read_text(encoding="utf-8").strip().split()[0].lower()
        actual = hashlib.sha256(data).hexdigest().lower()
        if actual != expected:
            raise ValueError(f"Wordlist SHA-256 mismatch: expected {expected}, got {actual}")

    words: list[str] = []
    for line in data.decode("utf-8").splitlines():
        line = line.strip()
        if not line:
            continue
        parts = line.split()
        words.append(parts[-1])

    if len(words) < 1024:
        raise ValueError(f"Wordlist too small ({len(words)} words)")
    return words


def main() -> int:
    parser = argparse.ArgumentParser(description="CSPRNG Diceware passphrase generator")
    parser.add_argument("--wordlist", type=Path, required=True)
    parser.add_argument("--sha256", type=Path, default=None)
    parser.add_argument("--words", type=int, default=6)
    parser.add_argument("--separator", default="-")
    parser.add_argument("--count", type=int, default=1)
    parser.add_argument("--capitalize", action="store_true")
    parser.add_argument("--append-digits", type=int, default=0)
    parser.add_argument("--json", action="store_true", help="Emit JSON output")
    args = parser.parse_args()

    if args.words < 1 or args.count < 1 or args.append_digits < 0:
        parser.error("counts must be positive (append-digits >= 0)")

    words = load_wordlist(args.wordlist, args.sha256)
    bits_per_word = math.log2(len(words))
    total_bits = args.words * bits_per_word + args.append_digits * math.log2(10)

    phrases: list[str] = []
    for _ in range(args.count):
        picks = [secrets.choice(words) for _ in range(args.words)]
        if args.capitalize:
            picks = [w.capitalize() for w in picks]
        phrase = args.separator.join(picks)
        if args.append_digits:
            digits = "".join(str(secrets.randbelow(10)) for _ in range(args.append_digits))
            phrase = f"{phrase}{args.separator}{digits}"
        phrases.append(phrase)

    entropy_bits = round(total_bits, 1)
    if args.json:
        payload = {
            "words": args.words,
            "count": args.count,
            "entropy_estimate_bits": entropy_bits,
            "passphrases": phrases,
        }
        print(json.dumps(payload))
        return 0

    for phrase in phrases:
        print(phrase)
    print(f"# entropy_estimate_bits={entropy_bits}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
