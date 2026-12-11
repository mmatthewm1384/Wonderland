from __future__ import annotations

import json
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Protocol

import numpy as np

from src.audio.erb_spectral_subtraction import (
    ErbFilterBankConfig,
    build_erb_weight_matrix,
    process_erb_spectral_subtraction,
)


class HapticSink(Protocol):
    """Abstract sink for no-speaker haptic frame payloads."""

    def emit(self, event: dict[str, object]) -> None: ...


class JsonlHapticSink:
    """Append-only JSONL sink for inspecting or forwarding haptic frames."""

    def __init__(self, output_path: Path) -> None:
        self.output_path = Path(output_path)
        self.output_path.parent.mkdir(parents=True, exist_ok=True)

    def emit(self, event: dict[str, object]) -> None:
        line = json.dumps(event, separators=(",", ":"), sort_keys=True)
        with self.output_path.open("a", encoding="utf-8") as fh:
            fh.write(line + "\n")


@dataclass(frozen=True)
class NoSpeakerHapticProfile:
    target_rms: float = 0.10
    max_audio_peak: float = 0.80
    speaker_enabled: bool = False
    mute_audio_sink: bool = True
    base_amplitude: float = 0.45
    pulse_threshold: float = 0.20
    min_pulse_interval_ms: float = 60.0
    max_events_per_sec: float = 15.0

    def __post_init__(self) -> None:
        if not (0.0 < self.target_rms <= 0.50):
            raise ValueError("target_rms must be in (0.0, 0.50].")
        if not (0.0 < self.max_audio_peak <= 0.99):
            raise ValueError("max_audio_peak must be in (0.0, 0.99].")
        if not isinstance(self.speaker_enabled, bool) or not isinstance(self.mute_audio_sink, bool):
            raise ValueError("speaker_enabled and mute_audio_sink must be booleans.")
        if not (0.0 <= self.base_amplitude <= 0.85):
            raise ValueError("base_amplitude must be in [0.0, 0.85].")
        if not (0.0 <= self.pulse_threshold < 1.0):
            raise ValueError("pulse_threshold must be in [0.0, 1.0).")
        if self.min_pulse_interval_ms < 40.0:
            raise ValueError("min_pulse_interval_ms must be >= 40.0 ms.")
        if not (0.0 < self.max_events_per_sec <= 20.0):
            raise ValueError("max_events_per_sec must be in (0.0, 20.0].")


def normalize_for_tactile_analysis(
    cleaned_audio: np.ndarray,
    profile: NoSpeakerHapticProfile,
) -> np.ndarray:
    """Normalize cleaned audio to a bounded baseline without exceeding peak ceiling."""
    x = np.asarray(cleaned_audio, dtype=np.float64)
    if x.ndim != 1:
        raise ValueError("cleaned_audio must be a 1D array.")
    if not np.all(np.isfinite(x)):
        raise ValueError("cleaned_audio must contain only finite values.")
    if x.size == 0:
        return np.zeros(0, dtype=np.float64)

    rms = float(np.sqrt(np.mean(x * x)))
    if rms > 1e-12:
        scale = min(profile.target_rms / rms, 4.0)
        y = x * scale
    else:
        y = x.copy()

    peak = float(np.max(np.abs(y)))
    if peak > profile.max_audio_peak and peak > 1e-12:
        y = y * (profile.max_audio_peak / peak)

    return np.clip(y, -profile.max_audio_peak, profile.max_audio_peak)


class StreamingNoSpeakerHapticProcessor:
    """Stateful chunk processor for ERB spectral subtraction and no-speaker haptic emission."""

    def __init__(
        self,
        erb_cfg: ErbFilterBankConfig,
        profile: NoSpeakerHapticProfile,
        sink: HapticSink,
        seed_noise_frames: int = 8,
    ) -> None:
        if seed_noise_frames < 1:
            raise ValueError("seed_noise_frames must be >= 1.")
        self.erb_cfg = erb_cfg
        self.profile = profile
        self.sink = sink
        self.seed_noise_frames = seed_noise_frames
        self._win = np.hanning(erb_cfg.n_fft).astype(np.float64)
        self._win_sq = self._win ** 2
        self._weights, self._proj = build_erb_weight_matrix(erb_cfg)
        self.reset()

    def reset(self) -> None:
        """Reset all sample, overlap-add, noise PSD, gain, and rate-limiter state."""
        n_bins = self.erb_cfg.n_fft // 2 + 1
        self._sample_buf = np.zeros(0, dtype=np.float64)
        self._ola_out = np.zeros(0, dtype=np.float64)
        self._ola_win_sq = np.zeros(0, dtype=np.float64)
        self._noise_psd: np.ndarray | None = None
        self._seed_power_accum = np.zeros(n_bins, dtype=np.float64)
        self._seed_count = 0
        self._prev_band_gain = np.ones(self.erb_cfg.n_bands, dtype=np.float64)
        self._last_emit_s: float | None = None
        self._total_samples_seen = 0
        self._emitted_sample_cursor = 0
        self._fault_count = 0

    def recover_from_fault(
        self,
        reason: str,
        seed_noise_from: np.ndarray | None = None,
    ) -> dict[str, object]:
        """Explicitly clear corrupted stream state and optionally re-seed noise baseline."""
        self.reset()
        self._fault_count += 1
        if seed_noise_from is not None:
            seed = np.asarray(seed_noise_from, dtype=np.float64)
            if seed.ndim == 1 and seed.size > 0 and np.all(np.isfinite(seed)):
                self.process_chunk(seed)
        return {
            "status": "recovered",
            "reason": reason,
            "fault_count": self._fault_count,
            "speaker_enabled": self.profile.speaker_enabled,
            "audio_muted": (not self.profile.speaker_enabled) or self.profile.mute_audio_sink,
        }

    def _update_noise_and_gains(self, power_frame: np.ndarray) -> np.ndarray:
        """Update noise PSD and smoothed ERB band gains for a single power frame."""
        eps = 1e-12
        if self._noise_psd is None:
            self._seed_power_accum += power_frame
            self._seed_count += 1
            if self._seed_count < self.seed_noise_frames:
                return np.ones(power_frame.shape[0], dtype=np.float64)
            self._noise_psd = np.maximum(self._seed_power_accum / self._seed_count, eps)

        frame_energy = float(np.sum(power_frame))
        noise_energy = float(np.sum(self._noise_psd))
        snr_frame = frame_energy / (noise_energy + eps)
        update_weight = (
            self.erb_cfg.noise_alpha
            if snr_frame <= 2.5
            else min(0.995, self.erb_cfg.noise_alpha + 0.06)
        )

        cap_vec = 4.0 * self._noise_psd + eps
        capped_power = np.minimum(power_frame, cap_vec)
        self._noise_psd = update_weight * self._noise_psd + (1.0 - update_weight) * capped_power

        band_sig = self._weights @ power_frame
        band_noi = self._weights @ self._noise_psd
        band_gains = np.ones(self.erb_cfg.n_bands, dtype=np.float64)

        for b in range(self.erb_cfg.n_bands):
            sig_b = float(band_sig[b])
            noi_b = float(band_noi[b])
            snr_db = 10.0 * np.log10(max(sig_b / (noi_b + eps), eps))
            norm_snr = min(max((snr_db + 5.0) / 25.0, 0.0), 1.0)
            alpha_b = self.erb_cfg.alpha_max - norm_snr * (
                self.erb_cfg.alpha_max - self.erb_cfg.alpha_min
            )
            sub_power = sig_b - alpha_b * noi_b
            floor_power = self.erb_cfg.beta_floor * sig_b
            clean_b = sub_power if sub_power > floor_power else floor_power

            raw_gain = float(np.sqrt(max(clean_b, 0.0) / (sig_b + eps)))
            raw_gain = min(max(raw_gain, self.erb_cfg.beta_floor), 1.0)
            smooth_gain = (
                self.erb_cfg.gain_smooth * self._prev_band_gain[b]
                + (1.0 - self.erb_cfg.gain_smooth) * raw_gain
            )
            self._prev_band_gain[b] = smooth_gain
            band_gains[b] = smooth_gain

        return self._proj @ band_gains

    def _emit_haptic_for_block(
        self,
        block: np.ndarray,
        block_start_sample: int,
    ) -> list[dict[str, object]]:
        """Evaluate normalized tactile envelope and emit rate-limited no-speaker frames."""
        if block.size == 0:
            return []

        sr = float(self.erb_cfg.sample_rate)
        min_interval_s = max(
            self.profile.min_pulse_interval_ms / 1000.0,
            1.0 / self.profile.max_events_per_sec,
        )
        norm_scale = max(self.profile.max_audio_peak, 1e-9)
        env = float(np.sqrt(np.mean(block * block))) / norm_scale
        env_clamped = min(max(env, 0.0), 1.0)
        timestamp_s = block_start_sample / sr

        if env_clamped < self.profile.pulse_threshold:
            return []
        if self._last_emit_s is not None and (timestamp_s - self._last_emit_s) < min_interval_s:
            return []

        span = max(1.0 - self.profile.pulse_threshold, 1e-6)
        drive = min(max((env_clamped - self.profile.pulse_threshold) / span, 0.0), 1.0)
        amplitude = round(
            min(
                self.profile.base_amplitude,
                self.profile.base_amplitude * (0.35 + 0.65 * drive),
            ),
            4,
        )

        event: dict[str, object] = {
            "timestamp_s": round(timestamp_s, 4),
            "amplitude": amplitude,
            "cadence_ms": round(min_interval_s * 1000.0, 1),
            "speaker_enabled": self.profile.speaker_enabled,
            "audio_muted": (not self.profile.speaker_enabled) or self.profile.mute_audio_sink,
            "profile_summary": {
                "target_rms": self.profile.target_rms,
                "max_audio_peak": self.profile.max_audio_peak,
                "base_amplitude": self.profile.base_amplitude,
            },
        }
        self.sink.emit(event)
        self._last_emit_s = timestamp_s
        return [event]

    def process_chunk(self, chunk: np.ndarray) -> list[dict[str, object]]:
        """Ingest a 1D audio chunk, advance OLA & noise/gain state, and emit haptic frames."""
        x = np.asarray(chunk, dtype=np.float64)
        if x.ndim != 1:
            raise ValueError("chunk must be a 1D array.")
        if not np.all(np.isfinite(x)):
            raise ValueError("chunk must contain only finite values.")
        if x.size == 0:
            return []

        self._sample_buf = np.concatenate((self._sample_buf, x))
        self._total_samples_seen += x.size

        n_fft = self.erb_cfg.n_fft
        hop = self.erb_cfg.hop_length
        emitted: list[dict[str, object]] = []

        frames_processed = 0
        while (frames_processed + 1) * hop <= self._sample_buf.size:
            start = frames_processed * hop
            end = start + n_fft
            if end > self._sample_buf.size:
                break
            frame = self._sample_buf[start:end]
            spec = np.fft.rfft(frame * self._win)
            power = np.abs(spec) ** 2
            bin_gains = self._update_noise_and_gains(power)
            synth_frame = np.fft.irfft(spec * bin_gains, n=n_fft) * self._win

            if self._ola_out.size < end:
                grow = end - self._ola_out.size
                self._ola_out = np.pad(self._ola_out, (0, grow))
                self._ola_win_sq = np.pad(self._ola_win_sq, (0, grow))

            self._ola_out[start:end] += synth_frame
            self._ola_win_sq[start:end] += self._win_sq
            frames_processed += 1

        if frames_processed > 0:
            step_samples = frames_processed * hop
            self._sample_buf = self._sample_buf[step_samples:]

        hop_blocks = self._ola_out.size // hop
        if hop_blocks > 0:
            emit_len = hop_blocks * hop
            raw_ready = self._ola_out[:emit_len].copy()
            weights_ready = self._ola_win_sq[:emit_len]
            mask = weights_ready > 1e-8
            cleaned_ready = np.zeros_like(raw_ready)
            cleaned_ready[mask] = raw_ready[mask] / weights_ready[mask]

            self._ola_out = self._ola_out[emit_len:]
            self._ola_win_sq = self._ola_win_sq[emit_len:]

            norm_ready = normalize_for_tactile_analysis(cleaned_ready, self.profile)
            for b_idx in range(hop_blocks):
                b_start = b_idx * hop
                block = norm_ready[b_start : b_start + hop]
                emitted.extend(
                    self._emit_haptic_for_block(
                        block=block,
                        block_start_sample=self._emitted_sample_cursor + b_start,
                    )
                )
            self._emitted_sample_cursor += emit_len

        return emitted


def generate_haptic_frames(
    audio: np.ndarray,
    erb_cfg: ErbFilterBankConfig,
    profile: NoSpeakerHapticProfile,
    sink: HapticSink,
    noise_frames: int = 8,
) -> list[dict[str, object]]:
    """Batch helper preserving the one-shot no-speaker haptic pipeline."""
    cleaned = process_erb_spectral_subtraction(audio=audio, cfg=erb_cfg, noise_frames=noise_frames)
    normalized = normalize_for_tactile_analysis(cleaned_audio=cleaned, profile=profile)

    processor = StreamingNoSpeakerHapticProcessor(
        erb_cfg=erb_cfg,
        profile=profile,
        sink=sink,
        seed_noise_frames=noise_frames,
    )
    hop = erb_cfg.hop_length
    emitted: list[dict[str, object]] = []
    for idx in range(0, normalized.size, hop):
        window = normalized[idx : idx + hop]
        if window.size > 0:
            emitted.extend(processor._emit_haptic_for_block(block=window, block_start_sample=idx))
    return emitted


def profile_to_dict(profile: NoSpeakerHapticProfile) -> dict[str, object]:
    return asdict(profile)
