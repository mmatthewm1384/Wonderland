from __future__ import annotations

from dataclasses import dataclass

import numpy as np

from src.audio.erb_spectral_subtraction import ErbFilterBankConfig, build_erb_weight_matrix
from src.audio.haptic_no_speaker_bridge import NoSpeakerHapticProfile


@dataclass(frozen=True)
class CovertChannelConfig:
    sample_rate: int = 16000
    symbol_duration_ms: float = 40.0
    f_space_hz: float = 420.0
    f_mark_hz: float = 980.0
    formant_f1_hz: float = 500.0
    formant_f2_hz: float = 1650.0
    mode: str = "fsk"  # "fsk" or "formant"
    tx_amplitude: float = 0.25
    snr_db: float = 15.0
    jam_type: str = "none"  # "none", "broadband", "narrowband", "burst"
    jam_jsr_db: float = 6.0
    jam_tone_hz: float = 980.0
    jam_duty_cycle: float = 0.35
    jam_ratio_threshold: float = 2.2
    narrowband_imbalance_threshold: float = 4.0
    seed: int = 101

    def __post_init__(self) -> None:
        nyquist = 0.5 * self.sample_rate
        if self.sample_rate < 4000:
            raise ValueError("sample_rate must be >= 4000 Hz.")
        if self.symbol_duration_ms < 5.0:
            raise ValueError("symbol_duration_ms must be >= 5.0 ms.")
        if self.mode not in ("fsk", "formant"):
            raise ValueError("mode must be 'fsk' or 'formant'.")
        if not (80.0 <= self.f_space_hz < nyquist) or not (80.0 <= self.f_mark_hz < nyquist):
            raise ValueError("FSK frequencies must lie in [80.0, Nyquist).")
        if self.jam_type not in ("none", "broadband", "narrowband", "burst"):
            raise ValueError("Invalid jam_type.")
        if not (0.0 < self.tx_amplitude <= 0.85):
            raise ValueError("tx_amplitude must be in (0.0, 0.85].")
        if not (0.0 < self.jam_duty_cycle <= 1.0):
            raise ValueError("jam_duty_cycle must be in (0.0, 1.0].")
        if self.jam_ratio_threshold <= 1.0:
            raise ValueError("jam_ratio_threshold must be > 1.0.")
        if self.narrowband_imbalance_threshold <= 1.0:
            raise ValueError("narrowband_imbalance_threshold must be > 1.0.")


def _tone_energy(segment: np.ndarray, sample_rate: int, freq_hz: float) -> float:
    """Measure spectral energy at freq_hz using Goertzel's algorithm."""
    n = segment.size
    if n == 0:
        return 0.0
    k = int(round((n * freq_hz) / sample_rate))
    omega = (2.0 * np.pi * k) / n
    coeff = 2.0 * np.cos(omega)
    s_prev = 0.0
    s_prev2 = 0.0
    for sample in segment:
        s_curr = float(sample) + coeff * s_prev - s_prev2
        s_prev2 = s_prev
        s_prev = s_curr
    power = s_prev2 * s_prev2 + s_prev * s_prev - coeff * s_prev * s_prev2
    return max(float(power), 0.0) / n


def modulate_bits(
    bits: np.ndarray,
    cfg: CovertChannelConfig,
    profile: NoSpeakerHapticProfile | None = None,
) -> np.ndarray:
    """Modulate a 1D binary array (0/1) into a bounded waveform."""
    b = np.asarray(bits, dtype=np.int64)
    if b.ndim != 1 or not np.all((b == 0) | (b == 1)):
        raise ValueError("bits must be a 1D array of 0 and 1 values.")

    cap = cfg.tx_amplitude
    if profile is not None:
        cap = min(cap, profile.base_amplitude, profile.max_audio_peak)

    samples_per_sym = max(1, int(round((cfg.symbol_duration_ms / 1000.0) * cfg.sample_rate)))
    if b.size == 0:
        return np.zeros(0, dtype=np.float64)

    env = np.ones(samples_per_sym, dtype=np.float64)
    ramp = max(1, samples_per_sym // 8)
    taper = 0.5 * (1.0 - np.cos(np.pi * np.arange(ramp) / ramp))
    env[:ramp] = taper
    env[-ramp:] = taper[::-1]

    out = np.zeros(b.size * samples_per_sym, dtype=np.float64)
    t_sym = np.arange(samples_per_sym, dtype=np.float64) / cfg.sample_rate
    for idx, bit in enumerate(b):
        start = idx * samples_per_sym
        end = start + samples_per_sym
        if cfg.mode == "fsk":
            freq = cfg.f_mark_hz if bit == 1 else cfg.f_space_hz
            wave = np.sin(2.0 * np.pi * freq * t_sym)
        else:
            f1 = cfg.formant_f1_hz
            f2 = cfg.formant_f2_hz * (1.18 if bit == 1 else 0.86)
            wave = 0.65 * np.sin(2.0 * np.pi * f1 * t_sym) + 0.35 * np.sin(2.0 * np.pi * f2 * t_sym)
        out[start:end] = np.clip(cap * env * wave, -cap, cap)

    return out


def apply_channel_and_jamming(
    tx_signal: np.ndarray,
    cfg: CovertChannelConfig,
) -> np.ndarray:
    """Add AWGN background noise and optional jamming to a transmitted waveform."""
    x = np.asarray(tx_signal, dtype=np.float64)
    if x.ndim != 1 or not np.all(np.isfinite(x)):
        raise ValueError("tx_signal must be a finite 1D array.")
    if x.size == 0:
        return np.zeros(0, dtype=np.float64)

    rng = np.random.default_rng(cfg.seed)
    sig_power = float(np.mean(x * x))
    if sig_power <= 1e-15:
        sig_power = (cfg.tx_amplitude ** 2) * 0.25

    noise_power = sig_power / (10.0 ** (cfg.snr_db / 10.0))
    rx = x + np.sqrt(noise_power) * rng.standard_normal(x.size)

    if cfg.jam_type != "none":
        jam_power = sig_power * (10.0 ** (cfg.jam_jsr_db / 10.0))
        t = np.arange(x.size, dtype=np.float64) / cfg.sample_rate
        if cfg.jam_type == "narrowband":
            jam_wave = np.sqrt(2.0 * jam_power) * np.sin(2.0 * np.pi * cfg.jam_tone_hz * t)
        elif cfg.jam_type == "broadband":
            jam_wave = np.sqrt(jam_power) * rng.standard_normal(x.size)
        else:
            period = max(1, int(0.25 * cfg.sample_rate))
            active_len = max(1, int(period * cfg.jam_duty_cycle))
            mask = ((np.arange(x.size) % period) < active_len).astype(np.float64)
            jam_wave = np.sqrt(jam_power / cfg.jam_duty_cycle) * rng.standard_normal(x.size) * mask
        rx = rx + jam_wave

    return rx


def demodulate_and_detect_jamming(
    rx_signal: np.ndarray,
    cfg: CovertChannelConfig,
    n_bits: int,
    erb_cfg: ErbFilterBankConfig | None = None,
    reference_bits: np.ndarray | None = None,
    baseline_signal: np.ndarray | None = None,
) -> dict[str, object]:
    """Demodulate bits and detect broadband, burst, or narrowband jamming per symbol."""
    y = np.asarray(rx_signal, dtype=np.float64)
    if y.ndim != 1 or not np.all(np.isfinite(y)):
        raise ValueError("rx_signal must be a finite 1D array.")
    if n_bits < 0:
        raise ValueError("n_bits must be >= 0.")

    samples_per_sym = max(1, int(round((cfg.symbol_duration_ms / 1000.0) * cfg.sample_rate)))
    expected_len = n_bits * samples_per_sym
    if y.size < expected_len:
        raise ValueError("rx_signal is shorter than required for n_bits.")

    erb = erb_cfg or ErbFilterBankConfig(sample_rate=cfg.sample_rate)
    weights, _ = build_erb_weight_matrix(erb)
    _ = weights

    demod_bits = np.zeros(n_bits, dtype=np.int64)
    symbol_reports: list[dict[str, object]] = []
    jam_flags = 0

    sym_powers: list[float] = []
    tone_ratios: list[float] = []
    for i in range(n_bits):
        seg = y[i * samples_per_sym : (i + 1) * samples_per_sym]
        sym_powers.append(max(float(np.mean(seg * seg)), 1e-15))
        if cfg.mode == "fsk":
            e0 = _tone_energy(seg, cfg.sample_rate, cfg.f_space_hz)
            e1 = _tone_energy(seg, cfg.sample_rate, cfg.f_mark_hz)
        else:
            e0 = _tone_energy(seg, cfg.sample_rate, cfg.formant_f2_hz * 0.86)
            e1 = _tone_energy(seg, cfg.sample_rate, cfg.formant_f2_hz * 1.18)
        tone_ratios.append(max(e1, e0) / max(min(e1, e0), 1e-15))

    if baseline_signal is not None:
        base = np.asarray(baseline_signal, dtype=np.float64)
        if base.ndim != 1 or base.size == 0 or not np.all(np.isfinite(base)):
            raise ValueError("baseline_signal must be a non-empty finite 1D array.")
        noise_baseline = max(float(np.mean(base * base)), 1e-15)
    else:
        baseline_syms = max(1, n_bits // 4)
        noise_baseline = float(np.median(sym_powers[:baseline_syms])) if n_bits > 0 else 1e-12

    median_tone_ratio = float(np.median(tone_ratios)) if tone_ratios else 1.0

    for i in range(n_bits):
        seg = y[i * samples_per_sym : (i + 1) * samples_per_sym]
        p_sym = sym_powers[i]
        jam_ratio = p_sym / max(noise_baseline, 1e-15)

        if cfg.mode == "fsk":
            e_space = _tone_energy(seg, cfg.sample_rate, cfg.f_space_hz)
            e_mark = _tone_energy(seg, cfg.sample_rate, cfg.f_mark_hz)
            bit_hat = 1 if e_mark >= e_space else 0
            tone_contrast = abs(e_mark - e_space) / (e_mark + e_space + 1e-15)
        else:
            e_low = _tone_energy(seg, cfg.sample_rate, cfg.formant_f2_hz * 0.86)
            e_high = _tone_energy(seg, cfg.sample_rate, cfg.formant_f2_hz * 1.18)
            bit_hat = 1 if e_high >= e_low else 0
            tone_contrast = abs(e_high - e_low) / (e_high + e_low + 1e-15)

        power_jammed = (jam_ratio >= cfg.jam_ratio_threshold) and (tone_contrast < 0.35)
        narrowband_jammed = (jam_ratio >= cfg.jam_ratio_threshold) and (
            median_tone_ratio >= cfg.narrowband_imbalance_threshold
        )
        is_jammed = power_jammed or narrowband_jammed
        if is_jammed:
            jam_flags += 1

        demod_bits[i] = bit_hat
        symbol_reports.append(
            {
                "symbol_index": i,
                "bit_hat": int(bit_hat),
                "jam_ratio": round(jam_ratio, 4),
                "tone_contrast": round(tone_contrast, 4),
                "jamming_detected": bool(is_jammed),
            }
        )

    ber: float | None = None
    if reference_bits is not None:
        ref = np.asarray(reference_bits, dtype=np.int64)
        if ref.shape != (n_bits,):
            raise ValueError("reference_bits must have shape (n_bits,).")
        ber = float(np.mean(demod_bits != ref)) if n_bits > 0 else 0.0

    jam_fraction = (jam_flags / n_bits) if n_bits > 0 else 0.0
    if jam_fraction >= 0.50:
        channel_status = "jammed"
    elif jam_fraction > 0.0:
        channel_status = "partially_jammed"
    else:
        channel_status = "clear"

    return {
        "channel_status": channel_status,
        "jam_fraction": round(jam_fraction, 4),
        "jammed_symbols": jam_flags,
        "demodulated_bits": demod_bits.tolist(),
        "ber": round(ber, 6) if ber is not None else None,
        "symbols": symbol_reports,
    }


def apply_notch_filter(
    signal: np.ndarray,
    sample_rate: int,
    notch_hz: float = 980.0,
    half_bw_hz: float = 40.0,
    floor: float = 0.0,
) -> np.ndarray:
    """Attenuate a narrowband frequency region using a raised-cosine FFT notch."""
    x = np.asarray(signal, dtype=np.float64)
    if x.ndim != 1 or not np.all(np.isfinite(x)):
        raise ValueError("signal must be a finite 1D array.")
    if sample_rate < 4000:
        raise ValueError("sample_rate must be >= 4000 Hz.")
    if half_bw_hz <= 0.0:
        raise ValueError("half_bw_hz must be > 0.0.")
    if not (0.0 <= floor <= 1.0):
        raise ValueError("floor must be in [0.0, 1.0].")
    if x.size == 0:
        return np.zeros(0, dtype=np.float64)

    n = x.size
    n_fft = 1 << int(np.ceil(np.log2(max(n, 256))))
    freqs = np.fft.rfftfreq(n_fft, d=1.0 / sample_rate)
    spec = np.fft.rfft(x, n=n_fft)

    dist = np.abs(freqs - notch_hz)
    gain = np.ones_like(freqs, dtype=np.float64)
    in_band = dist <= half_bw_hz
    gain[in_band] = floor + (1.0 - floor) * 0.5 * (
        1.0 - np.cos(np.pi * dist[in_band] / half_bw_hz)
    )
    return np.fft.irfft(spec * gain, n=n_fft)[:n].astype(np.float64)


def apply_narrowband_gated_notch(
    rx_signal: np.ndarray,
    baseline_signal: np.ndarray,
    sample_rate: int = 16000,
    symbol_duration_ms: float = 40.0,
    notch_hz: float = 980.0,
    half_bw_hz: float = 40.0,
    floor: float = 0.0,
    power_ratio_threshold: float = 2.2,
    notch_concentration_threshold: float = 0.45,
    min_flagged_fraction: float = 0.25,
) -> tuple[np.ndarray, dict[str, float | bool]]:
    """Apply notch_hz attenuation only when narrowband jamming is detected."""
    rx = np.asarray(rx_signal, dtype=np.float64)
    base = np.asarray(baseline_signal, dtype=np.float64)
    if rx.ndim != 1 or not np.all(np.isfinite(rx)):
        raise ValueError("rx_signal must be a finite 1D array.")
    if base.ndim != 1 or base.size == 0 or not np.all(np.isfinite(base)):
        raise ValueError("baseline_signal must be a non-empty finite 1D array.")
    if sample_rate < 4000:
        raise ValueError("sample_rate must be >= 4000 Hz.")
    if not (0.0 <= min_flagged_fraction <= 1.0):
        raise ValueError("min_flagged_fraction must be in [0.0, 1.0].")

    sps = max(1, int(round((symbol_duration_ms / 1000.0) * sample_rate)))
    n_syms = rx.size // sps
    if n_syms == 0:
        return rx.copy(), {
            "notch_engaged": False,
            "flagged_fraction": 0.0,
            "max_notch_share": 0.0,
        }

    base_power = max(float(np.mean(base * base)), 1e-15)
    notched = apply_notch_filter(
        rx,
        sample_rate=sample_rate,
        notch_hz=notch_hz,
        half_bw_hz=half_bw_hz,
        floor=floor,
    )
    removed = rx - notched

    flagged_symbols = 0
    max_notch_share = 0.0
    for idx in range(n_syms):
        start, end = idx * sps, (idx + 1) * sps
        seg = rx[start:end]
        rem_seg = removed[start:end]
        sym_power = max(float(np.mean(seg * seg)), 1e-15)
        rem_power = max(float(np.mean(rem_seg * rem_seg)), 0.0)
        power_ratio = sym_power / base_power
        notch_share = rem_power / sym_power
        if notch_share > max_notch_share:
            max_notch_share = notch_share
        if power_ratio >= power_ratio_threshold and notch_share >= notch_concentration_threshold:
            flagged_symbols += 1

    flagged_fraction = flagged_symbols / n_syms
    engaged = flagged_fraction >= min_flagged_fraction
    out_signal = notched if engaged else rx.copy()
    return out_signal, {
        "notch_engaged": engaged,
        "flagged_fraction": round(flagged_fraction, 6),
        "max_notch_share": round(max_notch_share, 6),
    }
