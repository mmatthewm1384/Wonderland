from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

SYNAPSE_DIR = Path("/Users/wonderland/Wonderland/apps/Synapse")
BUILD_SCRIPT = SYNAPSE_DIR / "build_synapse_web.py"
GENERATED_HTML = SYNAPSE_DIR / "web" / "synapse-app.html"

NODE_HARNESS_TEMPLATE = """
const vm = require("vm");
const crypto = require("crypto");

const elements = new Proxy({}, {
  get(target, prop) {
    if (!target[prop]) {
      target[prop] = {
        value: "",
        textContent: "",
        innerHTML: "",
        style: {},
        dataset: {},
        max: "60",
        min: "0",
        step: "0.05",
        oninput: null,
        onchange: null,
        onclick: null,
        querySelectorAll() { return []; },
        appendChild() {},
        play() { return Promise.resolve(); },
        pause() {}
      };
    }
    return target[prop];
  }
});

const store = {};
const sandbox = {
  console,
  document: {
    getElementById(id) { return elements[id]; },
    querySelectorAll() { return []; },
    createElement() {
      return { style: {}, dataset: {}, innerHTML: "", appendChild() {} };
    }
  },
  window: {
    addEventListener() {},
    SpeechRecognition: null,
    webkitSpeechRecognition: null
  },
  localStorage: {
    getItem(k) { return Object.prototype.hasOwnProperty.call(store, k) ? store[k] : null; },
    setItem(k, v) { store[k] = String(v); }
  },
  crypto: {
    randomUUID() { return "00000000-0000-4000-8000-000000000001"; },
    subtle: {
      async digest(_alg, buf) {
        const hash = crypto.createHash("sha256").update(Buffer.from(buf)).digest();
        return hash.buffer.slice(hash.byteOffset, hash.byteOffset + hash.byteLength);
      }
    }
  },
  requestAnimationFrame() { return 1; },
  cancelAnimationFrame() {},
  setTimeout,
  URL: { createObjectURL() { return "blob:mock"; }, revokeObjectURL() {} },
  Blob: class Blob { constructor(parts) { this.parts = parts; } },
  TextEncoder,
  Number,
  String,
  Math,
  Array,
  Object,
  JSON
};

const rawJs = __JS_SOURCE_JSON__;
const hookNeedle = "render();";
const hookIdx = rawJs.lastIndexOf(hookNeedle);
if (hookIdx === -1) {
  throw new Error("Failed to locate render(); hook in synapse-app.html script");
}

const exportBlock = `
globalThis.__SYNAPSE_API__ = {
  state,
  parseSubtitles,
  formatCueTiming,
  activeCue,
  buildEntryHashInput,
  computeEntryHash,
  verifyAllEntries
};
`;

const patchedJs =
  rawJs.slice(0, hookIdx) +
  exportBlock +
  rawJs.slice(hookIdx);

vm.createContext(sandbox);
vm.runInContext(patchedJs, sandbox);

(async () => {
  const api = vm.runInContext("globalThis.__SYNAPSE_API__", sandbox);
  api.elements = elements;
  const srt = [
    "1",
    "00:00:02,000 --> 00:00:05,000",
    "Second cue line",
    ""
  ].join("\\n");
  api.state.cues = api.parseSubtitles(srt);
  if (api.state.cues.length !== 1) {
    throw new Error("Expected 1 parsed SRT cue");
  }

  // At t=3.0s with subDelay=-1.5s, shifted window is 0.5s..3.5s (still active)
  api.state.time = 3.0;
  api.state.subDelay = -1.5;
  const shiftedCue = api.activeCue();
  if (!shiftedCue || shiftedCue.text !== "Second cue line") {
    throw new Error("Expected shifted cue to remain active at t=3.0 with subDelay=-1.5");
  }
  const timingLabel = api.formatCueTiming(shiftedCue, api.state.subDelay);
  if (!timingLabel.includes("shifted 00:00.50-00:03.50")) {
    throw new Error("Unexpected shifted cue timing format: " + timingLabel);
  }

  // Commit with whitespace note -> falls back to active cue text
  api.elements.noteInput.value = "   ";
  await api.elements.commitBtn.onclick();
  if (api.state.entries.length !== 1) {
    throw new Error("Expected 1 committed entry");
  }
  if (api.state.entries[0].text !== "Second cue line") {
    throw new Error("Expected empty note to fall back to cue text, got: " + api.state.entries[0].text);
  }
  await api.verifyAllEntries();
  if (api.state.entries[0]._hashStatus !== "VERIFIED") {
    throw new Error("Expected entry to verify cleanly");
  }

  // Missing cue case: move playhead outside cue window, commit with blank note -> [EMPTY] and cueTiming="none"
  api.state.time = 40.0;
  api.state.subDelay = 0;
  api.elements.noteInput.value = "";
  await api.elements.commitBtn.onclick();
  const emptyEntry = api.state.entries[0];
  if (emptyEntry.text !== "[EMPTY]" || emptyEntry.cueTiming !== "none") {
    throw new Error("Expected [EMPTY] and cueTiming=none, got: " + JSON.stringify(emptyEntry));
  }

  // Tamper with recorded subDelay without updating hash -> MISMATCH
  emptyEntry.subDelay = 1.25;
  await api.verifyAllEntries();
  if (emptyEntry._hashStatus !== "MISMATCH") {
    throw new Error("Expected MISMATCH after tampering with subDelay, got: " + emptyEntry._hashStatus);
  }

  // Build a valid ledger entry via commit flow, then export/import valid & tampered synapse-ledger.json
  api.state.entries = [];
  api.state.sourceName = "ledger-source.srt";
  api.state.time = 2.5;
  api.state.subDelay = -0.25;
  api.state.audioDelay = 0.05;
  api.state.speed = 1.25;
  api.elements.noteInput.value = "Valid imported ledger note";
  await api.elements.commitBtn.onclick();
  const validEntry = { ...api.state.entries[0] };
  delete validEntry._hashStatus;

  const tamperedEntry = {
    ...validEntry,
    id: "00000000-0000-4000-8000-000000000099",
    text: "Tampered imported ledger note"
  };

  api.state.entries = [];
  const validLedgerJson = JSON.stringify([validEntry], null, 2);
  await api.elements.filePicker.onchange({
    target: {
      files: [
        {
          name: "synapse-ledger.json",
          async text() { return validLedgerJson; }
        }
      ]
    }
  });
  if (api.state.entries.length !== 1 || api.state.entries[0]._hashStatus !== "VERIFIED") {
    throw new Error("Expected valid synapse-ledger.json import to verify with status VERIFIED, got: " + JSON.stringify(api.state.entries[0]));
  }

  const tamperedLedgerJson = JSON.stringify([validEntry, tamperedEntry], null, 2);
  await api.elements.filePicker.onchange({
    target: {
      files: [
        {
          name: "synapse-ledger.json",
          async text() { return tamperedLedgerJson; }
        }
      ]
    }
  });
  const byId = new Map(api.state.entries.map(item => [item.id, item]));
  if (!byId.get(validEntry.id) || byId.get(validEntry.id)._hashStatus !== "VERIFIED") {
    throw new Error("Expected valid imported entry to remain VERIFIED");
  }
  if (!byId.get(tamperedEntry.id) || byId.get(tamperedEntry.id)._hashStatus !== "MISMATCH") {
    throw new Error("Expected tampered imported entry to be flagged as MISMATCH, got: " + JSON.stringify(byId.get(tamperedEntry.id)));
  }

  console.log("NODE_EDGE_TESTS_OK");
})().catch(err => {
  console.error(err);
  process.exit(1);
});
"""


def canonical_hash_input(entry: dict) -> str:
    source = str(entry.get("source") if entry.get("source") is not None else "No file loaded")
    raw_playhead = entry.get("playheadSec", 0)
    try:
        playhead_val = float(raw_playhead)
    except (TypeError, ValueError):
        playhead_val = 0.0
    if playhead_val != playhead_val or playhead_val in (float("inf"), float("-inf")):
        playhead_val = 0.0
    playhead_sec = int(playhead_val) if playhead_val.is_integer() else round(playhead_val, 6)

    raw_cue = entry.get("cueTiming")
    cue_timing = "none" if raw_cue is None or str(raw_cue) == "" else str(raw_cue)

    def _num(val, default: float) -> int | float:
        try:
            num = float(val)
        except (TypeError, ValueError):
            return default
        if num != num or num in (float("inf"), float("-inf")):
            return default
        return int(num) if num.is_integer() else round(num, 6)

    sub_delay = _num(entry.get("subDelay", 0), 0)
    audio_delay = _num(entry.get("audioDelay", 0), 0)
    speed = _num(entry.get("speed", 1), 1)
    normalized_text = (
        str(entry.get("text") if entry.get("text") is not None else "")
        .replace("\r\n", "\n")
        .replace("\r", "\n")
    )
    return (
        f"{source}|t={playhead_sec}|cue={cue_timing}|"
        f"subDelay={sub_delay}|audioDelay={audio_delay}|speed={speed}|text={normalized_text}"
    )


def compute_sha256_hex(payload: str) -> str:
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()


class SynapseEdgeCaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        proc = subprocess.run(
            [sys.executable, "-W", "error", str(BUILD_SCRIPT)],
            capture_output=True,
            text=True,
        )
        if proc.returncode != 0:
            raise AssertionError(f"build_synapse_web.py failed: {proc.stderr or proc.stdout}")
        cls.html = GENERATED_HTML.read_text(encoding="utf-8")

    def test_generated_html_contains_edge_case_guards(self) -> None:
        for token in (
            "parseSubtitles",
            "formatCueTiming",
            "buildEntryHashInput",
            "computeEntryHash",
            "verifyAllEntries",
            "cueFallback",
            "MISMATCH",
            "VERIFIED",
        ):
            self.assertIn(token, self.html, f"Expected token missing in synapse-app.html: {token}")

    def test_empty_notes_and_missing_cue_defaults(self) -> None:
        missing_cue_entry = {
            "source": "field-recording.wav",
            "playheadSec": 14.25,
            "cueTiming": None,
            "subDelay": 0,
            "audioDelay": 0,
            "speed": 1.0,
            "text": "[EMPTY]",
        }
        digest_a = compute_sha256_hex(canonical_hash_input(missing_cue_entry))
        digest_b = compute_sha256_hex(
            canonical_hash_input({**missing_cue_entry, "cueTiming": ""})
        )
        self.assertEqual(len(digest_a), 64)
        self.assertEqual(digest_a, digest_b)

    def test_shifted_subdelay_window_and_tamper_detection(self) -> None:
        base_entry = {
            "source": "session.srt",
            "playheadSec": 3.2,
            "cueTiming": "00:02.00-00:05.00 (shifted 00:00.00-00:03.00)",
            "subDelay": -2.0,
            "audioDelay": 0.15,
            "speed": 1.0,
            "text": "Shifted subtitle cue text",
        }
        original_hash = compute_sha256_hex(canonical_hash_input(base_entry))

        tampered_delay = {**base_entry, "subDelay": -1.5}
        tampered_cue = {**base_entry, "cueTiming": "00:02.00-00:05.00 (shifted 00:00.50-00:03.50)"}
        tampered_text = {**base_entry, "text": "Shifted subtitle cue text [edited]"}

        self.assertNotEqual(original_hash, compute_sha256_hex(canonical_hash_input(tampered_delay)))
        self.assertNotEqual(original_hash, compute_sha256_hex(canonical_hash_input(tampered_cue)))
        self.assertNotEqual(original_hash, compute_sha256_hex(canonical_hash_input(tampered_text)))

    @unittest.skipUnless(shutil.which("node"), "node runtime not installed")
    def test_js_subtitles_subdelay_and_tamper_verification_in_node(self) -> None:
        script_start = self.html.index("<script>") + len("<script>")
        script_end = self.html.index("</script>", script_start)
        js_body = self.html[script_start:script_end]

        harness = NODE_HARNESS_TEMPLATE.replace("__JS_SOURCE_JSON__", json.dumps(js_body))
        proc = subprocess.run(["node", "-e", harness], capture_output=True, text=True)
        self.assertEqual(
            proc.returncode,
            0,
            f"Node test harness failed:\n{proc.stderr}\n{proc.stdout}",
        )
        self.assertIn("NODE_EDGE_TESTS_OK", proc.stdout)


if __name__ == "__main__":
    unittest.main(verbosity=2)
