from __future__ import annotations

import json
from pathlib import Path

import numpy as np
import pytest

from src.audio.erb_spectral_subtraction import ErbFilterBankConfig
from src.audio.haptic_no_speaker_bridge import (
    JsonlHapticSink,
    NoSpeakerHapticProfile,
    StreamingNoSpeakerHapticProcessor,
    generate_haptic_frames,
    normalize_for_tactile_analysis,
    profile_to_dict,
)


def test_profile_validation_and_normalization_bounds() -> None:
    with pytest.raises(ValueError):
        NoSpeakerHapticProfile(target_rms=0.0)
    with pytest.raises(ValueError):
        NoSpeakerHapticProfile(max_audio_peak=1.0)
    with pytest.raises(ValueError):
        NoSpeakerHapticProfile(min_pulse_interval_ms=20.0)

    profile = NoSpeakerHapticProfile(
        target_rms=0.10,
        max_audio_peak=0.25,
        base_amplitude=0.40,
        pulse_threshold=0.10,
        min_pulse_interval_ms=60.0,
        max_events_per_sec=15.0,
    )
    assert profile_to_dict(profile)["speaker_enabled"] is False

    loud = np.ones(1600, dtype=np.float64) * 2.0
    norm = normalize_for_tactile_analysis(loud, profile)
    assert norm.shape == loud.shape
    assert float(np.max(np.abs(norm))) <= profile.max_audio_peak + 1e-12


def test_streaming_processor_sink_and_fault_recovery(tmp_path: Path) -> None:
    jsonl_path = tmp_path / "haptic_frames.jsonl"
    sink = JsonlHapticSink(jsonl_path)
    erb_cfg = ErbFilterBankConfig(sample_rate=16000, n_fft=512, hop_length=256, n_bands=12)
    profile = NoSpeakerHapticProfile(
        target_rms=0.12,
        max_audio_peak=0.50,
        base_amplitude=0.45,
        pulse_threshold=0.05,
        min_pulse_interval_ms=60.0,
        max_events_per_sec=15.0,
    )
    proc = StreamingNoSpeakerHapticProcessor(
        erb_cfg=erb_cfg,
        profile=profile,
        sink=sink,
        seed_noise_frames=2,
    )

    t = np.arange(3200, dtype=np.float64) / 16000.0
    tone = 0.30 * np.sin(2.0 * np.pi * 500.0 * t)
    emitted = proc.process_chunk(tone[:1600]) + proc.process_chunk(tone[1600:])
    assert len(emitted) >= 1
    assert jsonl_path.is_file()

    lines = [json.loads(line) for line in jsonl_path.read_text(encoding="utf-8").splitlines() if line.strip()]
    assert len(lines) == len(emitted)
    assert all(ev["speaker_enabled"] is False and ev["audio_muted"] is True for ev in lines)

    rec = proc.recover_from_fault("test_reset", seed_noise_from=0.01 * np.ones(1024, dtype=np.float64))
    assert rec["status"] == "recovered"
    assert rec["fault_count"] == 1


def test_generate_haptic_frames_batch(tmp_path: Path) -> None:
    sink = JsonlHapticSink(tmp_path / "batch_frames.jsonl")
    erb_cfg = ErbFilterBankConfig(sample_rate=16000, n_fft=512, hop_length=256, n_bands=12)
    profile = NoSpeakerHapticProfile(pulse_threshold=0.05)
    t = np.arange(2048, dtype=np.float64) / 16000.0
    signal = 0.25 * np.sin(2.0 * np.pi * 650.0 * t)

    frames = generate_haptic_frames(signal, erb_cfg, profile, sink, noise_frames=2)
    assert isinstance(frames, list)
