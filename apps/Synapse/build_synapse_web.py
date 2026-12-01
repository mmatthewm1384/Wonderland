from pathlib import Path

SYNAPSE_HTML = r"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>SYNAPSE</title>
<style>
  :root {
    --bg: #05070A;
    --surface: #0E1218;
    --border: rgba(255, 255, 255, 0.12);
    --accent: #B00040;
    --cyan: #00F0FF;
    --mint: #00FF66;
    --text: #F4F7FB;
    --muted: rgba(244, 247, 251, 0.68);
    --mono: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace;
    --sans: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Segoe UI", Roboto, sans-serif;
  }

  * { box-sizing: border-box; }

  body {
    margin: 0;
    background: var(--bg);
    color: var(--text);
    font-family: var(--sans);
  }

  .app {
    max-width: 680px;
    margin: 0 auto;
    padding: 20px 16px 40px;
    display: flex;
    flex-direction: column;
    gap: 14px;
  }

  .header {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 12px 16px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 12px;
  }

  .title {
    margin: 0;
    font-family: var(--mono);
    font-size: 0.95rem;
    letter-spacing: 0.14em;
  }

  .status {
    font-family: var(--mono);
    font-size: 0.75rem;
    color: var(--cyan);
  }

  .panel {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 12px;
    padding: 16px;
    display: flex;
    flex-direction: column;
    gap: 12px;
  }

  .row {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 8px;
  }

  .between {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
  }

  button {
    background: #141A23;
    color: var(--text);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 8px 12px;
    font-family: var(--mono);
    font-size: 0.78rem;
    cursor: pointer;
  }

  button:hover { border-color: rgba(255, 255, 255, 0.3); }
  button.primary { background: var(--accent); border-color: var(--accent); color: #fff; font-weight: 700; }
  button.mint { background: var(--mint); border-color: var(--mint); color: #05070A; font-weight: 700; }

  input[type="range"] { width: 100%; accent-color: var(--accent); cursor: pointer; }
  input[type="range"].cyan { accent-color: var(--cyan); }
  input[type="range"].mint { accent-color: var(--mint); }

  .time-bar {
    display: flex;
    justify-content: space-between;
    font-family: var(--mono);
    font-size: 0.75rem;
    color: var(--muted);
  }

  .mono { font-family: var(--mono); }
  .cyan { color: var(--cyan); }
  .mint-txt { color: var(--mint); }
  .accent-txt { color: var(--accent); }

  .sub-box {
    background: var(--bg);
    border: 1px solid rgba(0, 255, 102, 0.25);
    border-radius: 10px;
    padding: 14px;
    min-height: 76px;
    display: flex;
    flex-direction: column;
    justify-content: center;
    gap: 4px;
  }

  textarea {
    width: 100%;
    background: var(--bg);
    color: var(--text);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 10px;
    font-family: var(--sans);
    font-size: 0.9rem;
  }

  .entry {
    background: var(--bg);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 10px 12px;
    display: flex;
    flex-direction: column;
    gap: 4px;
  }

  .hash {
    font-family: var(--mono);
    font-size: 0.72rem;
    color: var(--muted);
    word-break: break-all;
  }
</style>
</head>
<body>
<div class="app">
  <div class="header">
    <h1 class="title">SYNAPSE</h1>
    <span id="statusText" class="status">READY</span>
  </div>

  <div class="panel">
    <div class="between">
      <strong id="sourceTitle" class="mono" style="font-size:0.82rem;">No file loaded</strong>
      <div class="row">
        <button id="playBtn" class="primary">Play</button>
        <button id="importBtn">Import</button>
        <input id="filePicker" type="file" accept="audio/*,video/*,.srt,.vtt,.json,.txt" style="display:none;" />
      </div>
    </div>

    <audio id="audioEl"></audio>

    <div>
      <input id="seekSlider" type="range" min="0" max="60" step="0.05" value="0" />
      <div class="time-bar">
        <span id="currClock">00:00.00</span>
        <span id="audioClock" class="cyan">Audio 00:00.00</span>
        <span id="durClock">01:00.00</span>
      </div>
    </div>
  </div>

  <div class="panel">
    <div class="between">
      <span class="mono" style="font-size:0.78rem;color:var(--accent);">VLC CONTROLS</span>
      <button id="resetAllBtn">Reset</button>
    </div>

    <div>
      <div class="between">
        <span>Subtitles Delay</span>
        <span id="subDelayReadout" class="mono mint-txt">+0.00 s</span>
      </div>
      <input id="subDelaySlider" class="mint" type="range" min="-5" max="5" step="0.05" value="0" />
      <div class="row">
        <button data-sub-step="-0.05">-50ms</button>
        <button data-sub-step="0.05">+50ms</button>
        <button id="subZeroBtn">0s</button>
      </div>
    </div>

    <div>
      <div class="between">
        <span>Audio Delay</span>
        <span id="audioDelayReadout" class="mono cyan">+0.00 s</span>
      </div>
      <input id="audioDelaySlider" class="cyan" type="range" min="-5" max="5" step="0.05" value="0" />
      <div class="row">
        <button data-aud-step="-0.05">-50ms</button>
        <button data-aud-step="0.05">+50ms</button>
        <button id="audZeroBtn">0s</button>
      </div>
    </div>

    <div>
      <div class="between">
        <span>Playback Speed</span>
        <span id="speedReadout" class="mono accent-txt">1.00x</span>
      </div>
      <input id="speedSlider" type="range" min="0.5" max="2.0" step="0.05" value="1.0" />
      <div class="row" id="speedPresets">
        <button data-speed="0.75">0.75x</button>
        <button data-speed="1">1.0x</button>
        <button data-speed="1.25">1.25x</button>
        <button data-speed="1.5">1.5x</button>
        <button data-speed="2">2.0x</button>
      </div>
    </div>
  </div>

  <div class="panel">
    <div class="sub-box">
      <div id="subLine" style="font-size:1rem;font-weight:600;">No active subtitle</div>
      <div id="subTiming" class="mono" style="font-size:0.72rem;color:var(--muted);">Playhead 00:00.00</div>
    </div>

    <div class="row">
      <button id="micBtn">Record Mic</button>
      <button id="commitBtn" class="mint">Commit Hash</button>
    </div>

    <textarea id="noteInput" rows="2" placeholder="Transcript or note..."></textarea>

    <div class="row">
      <button id="jsonBtn">Export JSON</button>
      <button id="mdBtn">Export MD</button>
      <button id="csvBtn">Export CSV</button>
      <button id="verifyBtn">Verify Hashes</button>
    </div>

    <div id="entriesContainer" style="display:flex;flex-direction:column;gap:8px;"></div>
  </div>
</div>

<script>
(() => {
  const KEY = "synapse.app.entries.v1";

  const state = {
    playing: false,
    time: 0,
    duration: 60,
    subDelay: 0,
    audioDelay: 0,
    speed: 1.0,
    sourceName: "No file loaded",
    hasMedia: false,
    cues: [
      { start: 1.0, end: 4.5, text: "Synapse ready." },
      { start: 5.0, end: 9.0, text: "Adjust subtitles delay, audio delay, and playback speed." }
    ],
    entries: []
  };

  try {
    const saved = JSON.parse(localStorage.getItem(KEY) || "[]");
    if (Array.isArray(saved)) state.entries = saved;
  } catch (_) {}

  const $ = id => document.getElementById(id);
  let raf = null;
  let lastMs = null;

  function fmt(sec) {
    const v = Math.max(0, Number(sec) || 0);
    const m = Math.floor(v / 60);
    const s = Math.floor(v % 60);
    const cs = Math.floor((v - Math.floor(v)) * 100);
    return `${String(m).padStart(2, "0")}:${String(s).padStart(2, "0")}.${String(cs).padStart(2, "0")}`;
  }

  function fmtSigned(sec) {
    const v = Number(sec) || 0;
    return `${v >= 0 ? "+" : ""}${v.toFixed(2)} s`;
  }

  function clampOffset(v) {
    return Math.min(5, Math.max(-5, Number((Math.round(v / 0.05) * 0.05).toFixed(2))));
  }

  function effectiveAudioTime() {
    return Math.max(0, state.time + state.audioDelay);
  }

  function syncMedia() {
    if (!state.hasMedia) return;
    $("audioEl").playbackRate = state.speed;
    const target = Math.min(effectiveAudioTime(), $("audioEl").duration || effectiveAudioTime());
    if (Math.abs($("audioEl").currentTime - target) > 0.15) {
      $("audioEl").currentTime = target;
    }
  }

  function activeCue() {
    return state.cues.find(c => {
      const s = Math.max(0, c.start + state.subDelay);
      const e = Math.max(s + 0.2, c.end + state.subDelay);
      return state.time >= s && state.time <= e;
    }) || null;
  }

  function render() {
    $("sourceTitle").textContent = state.sourceName;
    $("playBtn").textContent = state.playing ? "Pause" : "Play";

    $("seekSlider").max = String(Math.max(1, state.duration));
    $("seekSlider").value = String(state.time);
    $("currClock").textContent = fmt(state.time);
    $("audioClock").textContent = `Audio ${fmt(effectiveAudioTime())}`;
    $("durClock").textContent = fmt(state.duration);

    $("subDelayReadout").textContent = fmtSigned(state.subDelay);
    $("subDelaySlider").value = String(state.subDelay);

    $("audioDelayReadout").textContent = fmtSigned(state.audioDelay);
    $("audioDelaySlider").value = String(state.audioDelay);

    $("speedReadout").textContent = `${state.speed.toFixed(2)}x`;
    $("speedSlider").value = String(state.speed);

    const cue = activeCue();
    $("subLine").textContent = cue ? cue.text : "No active subtitle";
    $("subTiming").textContent = `Playhead ${fmt(state.time)} | Sub Delay ${fmtSigned(state.subDelay)}`;

    $("entriesContainer").innerHTML = "";
    state.entries.forEach(item => {
      const status = item._hashStatus || "UNCHECKED";
      const badgeColor = status === "VERIFIED" ? "var(--mint)" : (status === "MISMATCH" ? "var(--accent)" : "var(--muted)");
      const div = document.createElement("div");
      div.className = "entry";
      div.innerHTML = `
        <div class="between">
          <strong style="font-size:0.82rem;">${esc(item.source)}</strong>
          <span class="mono" style="font-size:0.72rem;color:${badgeColor};">${esc(status)}</span>
        </div>
        <div class="mono cyan" style="font-size:0.72rem;">${Number(item.speed ?? 1).toFixed(2)}x | A:${fmtSigned(item.audioDelay ?? 0)} | S:${fmtSigned(item.subDelay ?? 0)}</div>
        <div class="mono" style="font-size:0.72rem;color:var(--mint);">Cue: ${esc(item.cueTiming || "none")} | Playhead ${fmt(item.playheadSec ?? 0)} | SubDelay ${fmtSigned(item.subDelay ?? 0)}</div>
        <div style="font-size:0.86rem;">${esc(item.text)}</div>
        <div class="hash">SHA-256: ${esc(item.hash)}</div>
      `;
      $("entriesContainer").appendChild(div);
    });
  }

  function esc(s) {
    return String(s).replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  }

  function stepFrame(ms) {
    if (!state.playing) return;
    if (lastMs != null) {
      state.time += ((ms - lastMs) / 1000) * state.speed;
      if (state.time >= state.duration) {
        state.time = state.duration;
        pause();
      }
    }
    lastMs = ms;
    render();
    if (state.playing) raf = requestAnimationFrame(stepFrame);
  }

  function play() {
    if (state.playing) return;
    state.playing = true;
    lastMs = null;
    if (state.hasMedia) {
      syncMedia();
      $("audioEl").play().catch(() => {});
    }
    raf = requestAnimationFrame(stepFrame);
    render();
  }

  function pause() {
    state.playing = false;
    lastMs = null;
    if (raf) cancelAnimationFrame(raf);
    if (state.hasMedia) $("audioEl").pause();
    render();
  }

  async function sha256(str) {
    const buf = new TextEncoder().encode(str);
    const sum = await crypto.subtle.digest("SHA-256", buf);
    return Array.from(new Uint8Array(sum)).map(b => b.toString(16).padStart(2, "0")).join("");
  }

  function saveFile(name, content, mime) {
    const blob = new Blob([content], { type: mime });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = name;
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }

  $("playBtn").onclick = () => state.playing ? pause() : play();
  $("importBtn").onclick = () => $("filePicker").click();

  function parseClockToSec(token) {
    const clean = String(token || "").trim().replace(",", ".");
    const parts = clean.split(":");
    if (parts.length === 3) {
      const h = Number(parts[0]);
      const m = Number(parts[1]);
      const s = Number(parts[2]);
      if ([h, m, s].every(Number.isFinite)) return h * 3600 + m * 60 + s;
    } else if (parts.length === 2) {
      const m = Number(parts[0]);
      const s = Number(parts[1]);
      if ([m, s].every(Number.isFinite)) return m * 60 + s;
    }
    return NaN;
  }

  function parseSubtitles(rawText) {
    const normalized = String(rawText || "").replace(/\r\n/g, "\n").replace(/\r/g, "\n").trim();
    if (!normalized) return [];
    const blocks = normalized.split(/\n\s*\n+/);
    const cues = [];
    const timeRe = /(\d{1,2}:\d{2}(?::\d{2})?[,.]\d{1,3})\s*-->\s*(\d{1,2}:\d{2}(?::\d{2})?[,.]\d{1,3})/;

    for (const block of blocks) {
      const lines = block.split("\n").map(l => l.trim()).filter(Boolean);
      if (!lines.length) continue;
      if (/^WEBVTT/i.test(lines[0]) || /^NOTE\b/i.test(lines[0]) || /^STYLE\b/i.test(lines[0])) continue;

      let timeLineIdx = lines.findIndex(l => timeRe.test(l));
      if (timeLineIdx === -1) continue;

      const match = lines[timeLineIdx].match(timeRe);
      if (!match) continue;

      const start = parseClockToSec(match[1]);
      const end = parseClockToSec(match[2]);
      if (!Number.isFinite(start) || !Number.isFinite(end) || end <= start) continue;

      const cueText = lines.slice(timeLineIdx + 1).join("\n").replace(/<[^>]+>/g, "").trim();
      if (!cueText) continue;

      cues.push({
        start: Number(start.toFixed(3)),
        end: Number(end.toFixed(3)),
        text: cueText
      });
    }

    return cues.sort((a, b) => a.start - b.start);
  }

  $("filePicker").onchange = async e => {
    const f = e.target.files && e.target.files[0];
    if (!f) return;
    pause();
    state.sourceName = f.name;
    if (/\.(srt|vtt)$/i.test(f.name)) {
      const txt = await f.text();
      const parsed = parseSubtitles(txt);
      $("noteInput").value = txt.slice(0, 3000);
      if (parsed.length > 0) {
        state.cues = parsed;
        const maxEnd = Math.max(...parsed.map(c => c.end));
        if (!state.hasMedia && maxEnd > state.duration) {
          state.duration = Number((maxEnd + 2).toFixed(2));
        }
        $("statusText").textContent = `CUES LOADED (${parsed.length})`;
      } else {
        $("statusText").textContent = "NO CUES PARSED";
      }
    } else if (/\.json$/i.test(f.name)) {
      const txt = await f.text();
      let parsedJson = null;
      try {
        parsedJson = JSON.parse(txt);
      } catch (_) {
        parsedJson = null;
      }

      const isLedgerArray = Array.isArray(parsedJson) &&
        parsedJson.length > 0 &&
        parsedJson.every(rec => rec && typeof rec === "object" && ("hash" in rec || "text" in rec));

      if (isLedgerArray) {
        const existingById = new Map(state.entries.map(e => [e.id, e]));
        let importedCount = 0;
        for (const rawItem of parsedJson) {
          if (!rawItem || typeof rawItem !== "object") continue;
          const { _hashStatus, ...cleanItem } = rawItem;
          const normalized = {
            id: String(cleanItem.id || crypto.randomUUID()),
            time: String(cleanItem.time || new Date().toISOString()),
            source: String(cleanItem.source ?? state.sourceName ?? "No file loaded"),
            playheadSec: Number.isFinite(Number(cleanItem.playheadSec)) ? Number(cleanItem.playheadSec) : 0,
            cueTiming: (cleanItem.cueTiming ?? "none") === "" ? "none" : String(cleanItem.cueTiming ?? "none"),
            text: String(cleanItem.text ?? ""),
            audioDelay: Number.isFinite(Number(cleanItem.audioDelay)) ? Number(cleanItem.audioDelay) : 0,
            subDelay: Number.isFinite(Number(cleanItem.subDelay)) ? Number(cleanItem.subDelay) : 0,
            speed: Number.isFinite(Number(cleanItem.speed)) ? Number(cleanItem.speed) : 1,
            hash: String(cleanItem.hash ?? "")
          };
          existingById.set(normalized.id, normalized);
          importedCount += 1;
        }
        state.entries = Array.from(existingById.values());
        try {
          const persistable = state.entries.map(({ _hashStatus, ...rest }) => rest);
          localStorage.setItem(KEY, JSON.stringify(persistable));
        } catch (_) {}
        await verifyAllEntries();
        $("statusText").textContent = `LEDGER IMPORTED (${importedCount})`;
      } else {
        $("noteInput").value = txt.slice(0, 3000);
        $("statusText").textContent = "JSON TEXT LOADED";
      }
    } else if (/\.txt$/i.test(f.name)) {
      const txt = await f.text();
      $("noteInput").value = txt.slice(0, 3000);
      $("statusText").textContent = "TEXT LOADED";
    } else {
      $("audioEl").src = URL.createObjectURL(f);
      state.hasMedia = true;
      $("audioEl").onloadedmetadata = () => {
        if (Number.isFinite($("audioEl").duration) && $("audioEl").duration > 0) {
          state.duration = Number($("audioEl").duration.toFixed(2));
        }
        render();
      };
      $("statusText").textContent = "MEDIA LOADED";
    }
    render();
  };

  $("seekSlider").oninput = e => {
    state.time = Number(e.target.value);
    syncMedia();
    render();
  };

  $("subDelaySlider").oninput = e => {
    state.subDelay = clampOffset(Number(e.target.value));
    render();
  };
  document.querySelectorAll("[data-sub-step]").forEach(b => {
    b.onclick = () => {
      state.subDelay = clampOffset(state.subDelay + Number(b.dataset.subStep));
      render();
    };
  });
  $("subZeroBtn").onclick = () => { state.subDelay = 0; render(); };

  $("audioDelaySlider").oninput = e => {
    state.audioDelay = clampOffset(Number(e.target.value));
    syncMedia();
    render();
  };
  document.querySelectorAll("[data-aud-step]").forEach(b => {
    b.onclick = () => {
      state.audioDelay = clampOffset(state.audioDelay + Number(b.dataset.audStep));
      syncMedia();
      render();
    };
  });
  $("audZeroBtn").onclick = () => { state.audioDelay = 0; syncMedia(); render(); };

  $("speedSlider").oninput = e => {
    state.speed = Number(Number(e.target.value).toFixed(2));
    syncMedia();
    render();
  };
  document.querySelectorAll("#speedPresets button").forEach(b => {
    b.onclick = () => {
      state.speed = Number(b.dataset.speed);
      syncMedia();
      render();
    };
  });

  $("resetAllBtn").onclick = () => {
    state.subDelay = 0;
    state.audioDelay = 0;
    state.speed = 1.0;
    syncMedia();
    render();
  };

  let rec = null;
  let recording = false;
  const SpeechAPI = window.SpeechRecognition || window.webkitSpeechRecognition;

  $("micBtn").onclick = () => {
    if (!SpeechAPI) {
      $("statusText").textContent = "NO SPEECH API";
      return;
    }
    if (recording && rec) {
      rec.stop();
      return;
    }
    rec = new SpeechAPI();
    rec.continuous = true;
    rec.interimResults = true;
    rec.lang = "en-US";
    rec.onstart = () => { recording = true; $("micBtn").textContent = "Stop Mic"; $("statusText").textContent = "RECORDING"; };
    rec.onresult = ev => {
      let out = "";
      for (let i = 0; i < ev.results.length; i++) out += ev.results[i][0].transcript;
      $("noteInput").value = out.trim();
    };
    rec.onend = () => { recording = false; $("micBtn").textContent = "Record Mic"; $("statusText").textContent = "READY"; };
    rec.start();
  };

  function formatCueTiming(cue, subDelay) {
    if (!cue) return "none";
    const shiftedStart = Math.max(0, cue.start + subDelay);
    const shiftedEnd = Math.max(shiftedStart + 0.2, cue.end + subDelay);
    return `${fmt(cue.start)}-${fmt(cue.end)} (shifted ${fmt(shiftedStart)}-${fmt(shiftedEnd)})`;
  }

  function buildEntryHashInput(entry) {
    const source = String(entry.source ?? "No file loaded");
    const rawPlayhead = Number(entry.playheadSec);
    const playheadSec = Number.isFinite(rawPlayhead) ? rawPlayhead : 0;
    const cueTiming = (entry.cueTiming ?? "none") === "" ? "none" : String(entry.cueTiming ?? "none");
    const rawSubDelay = Number(entry.subDelay);
    const subDelay = Number.isFinite(rawSubDelay) ? rawSubDelay : 0;
    const rawAudioDelay = Number(entry.audioDelay);
    const audioDelay = Number.isFinite(rawAudioDelay) ? rawAudioDelay : 0;
    const rawSpeed = Number(entry.speed);
    const speed = Number.isFinite(rawSpeed) ? rawSpeed : 1;
    const normalizedText = String(entry.text ?? "").replace(/\r\n/g, "\n").replace(/\r/g, "\n");
    return `${source}|t=${playheadSec}|cue=${cueTiming}|subDelay=${subDelay}|audioDelay=${audioDelay}|speed=${speed}|text=${normalizedText}`;
  }

  async function computeEntryHash(entry) {
    return sha256(buildEntryHashInput(entry));
  }

  async function verifyAllEntries() {
    let verifiedCount = 0;
    let mismatchCount = 0;
    for (const item of state.entries) {
      const recomputed = await computeEntryHash(item);
      if (item.hash && recomputed === item.hash) {
        item._hashStatus = "VERIFIED";
        verifiedCount += 1;
      } else {
        item._hashStatus = "MISMATCH";
        mismatchCount += 1;
      }
    }
    render();
    $("statusText").textContent = mismatchCount === 0
      ? `VERIFIED ${verifiedCount}/${state.entries.length}`
      : `MISMATCH ${mismatchCount}/${state.entries.length}`;
  }

  $("commitBtn").onclick = async () => {
    const cue = activeCue();
    const cueTiming = formatCueTiming(cue, state.subDelay);
    const playheadSec = Number(state.time.toFixed(2));
    const cueFallback = cue && String(cue.text || "").trim() ? String(cue.text).trim() : "[EMPTY]";
    const text = $("noteInput").value.trim() || cueFallback;
    const draftEntry = {
      id: crypto.randomUUID(),
      time: new Date().toISOString(),
      source: state.sourceName,
      playheadSec,
      cueTiming,
      text,
      audioDelay: state.audioDelay,
      subDelay: state.subDelay,
      speed: state.speed
    };
    draftEntry.hash = await computeEntryHash(draftEntry);
    draftEntry._hashStatus = "VERIFIED";
    state.entries.unshift(draftEntry);
    $("noteInput").value = "";
    try {
      const cleanEntries = state.entries.map(({ _hashStatus, ...rest }) => rest);
      localStorage.setItem(KEY, JSON.stringify(cleanEntries));
    } catch (_) {}
    $("statusText").textContent = `SAVED ${draftEntry.hash.slice(0, 8)}`;
    render();
  };

  $("verifyBtn").onclick = () => {
    verifyAllEntries();
  };

  $("jsonBtn").onclick = () => saveFile("synapse-ledger.json", JSON.stringify(state.entries, null, 2), "application/json");
  $("mdBtn").onclick = () => {
    const md = state.entries.map(e => `### ${e.source}\n- **SHA-256:** \`${e.hash}\`\n- **Cue Timing / SubDelay:** ${e.cueTiming || "none"} | ${fmtSigned(e.subDelay ?? 0)}\n- **Speed / Audio / Sub:** ${e.speed.toFixed(2)}x | ${fmtSigned(e.audioDelay)} | ${fmtSigned(e.subDelay ?? 0)}\n- **Text:** ${e.text}\n`).join("\n");
    saveFile("synapse-ledger.md", md || "# Synapse Ledger\n", "text/markdown");
  };
  $("csvBtn").onclick = () => {
    const q = v => `"${String(v).replace(/"/g, '""')}"`;
    const lines = ["id,time,source,playhead_sec,cue_timing,speed,audio_delay,sub_delay,sha256,text"];
    state.entries.forEach(e => lines.push([q(e.id), q(e.time), q(e.source), e.playheadSec ?? 0, q(e.cueTiming || "none"), e.speed, e.audioDelay, e.subDelay ?? 0, q(e.hash), q(e.text)].join(",")));
    saveFile("synapse-ledger.csv", lines.join("\n"), "text/csv");
  };

  render();
  verifyAllEntries();
})();
</script>
</body>
</html>
"""

def main() -> None:
    out_path = Path("/Users/wonderland/Wonderland/apps/Synapse/web/synapse-app.html")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(SYNAPSE_HTML, encoding="utf-8")
    print(f"Wrote {out_path} ({out_path.stat().st_size} bytes)")

if __name__ == "__main__":
    main()
