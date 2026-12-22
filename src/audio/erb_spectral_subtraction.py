from __future__ import annotations

from collections.abc import Callable
from dataclasses import dataclass
from typing import TYPE_CHECKING, Any, TypeVar

import numpy as np

_F = TypeVar("_F", bound=Callable[..., Any])

if TYPE_CHECKING:

    def njit(*args: Any, **kwargs: Any) -> Callable[[_F], _F]: ...

else:
    try:
        from numba import njit as _njit
    except ImportError:

        def _njit(*args: Any, **kwargs: Any) -> Callable[[_F], _F]:
            if args and callable(args[0]) and not kwargs:
                return args[0]  # type: ignore[return-value]

            def _decorator(fn: _F) -> _F:
                return fn

            return _decorator

    njit = _njit


def hz_to_erb(freq_hz: np.ndarray | float) -> np.ndarray:
    """Convert frequency in Hz to ERB-rate using Glasberg & Moore (1990)."""
    f = np.asarray(freq_hz, dtype=np.float64)
    if np.any(f < 0.0):
        raise ValueError("Frequencies must be non-negative.")
    return 21.4 * np.log10(1.0 + 0.00437 * f)


def erb_to_hz(erb_rate: np.ndarray | float) -> np.ndarray:
    """Convert ERB-rate back to frequency in Hz."""
    e = np.asarray(erb_rate, dtype=np.float64)
    return (10.0 ** (e / 21.4) - 1.0) / 0.00437


@dataclass(frozen=True)
class ErbFilterBankConfig:
    sample_rate: int = 16000
    n_fft: int = 512
    hop_length: int = 128
    n_bands: int = 32
    f_min: float = 80.0
    f_max: float | None = None
    alpha_max: float = 3.0
    alpha_min: float = 1.0
    beta_floor: float = 0.02
    noise_alpha: float = 0.92
    gain_smooth: float = 0.60

    def __post_init__(self) -> None:
        nyquist = 0.5 * self.sample_rate
        max_f = nyquist if self.f_max is None else self.f_max
        if self.sample_rate <= 0:
            raise ValueError("sample_rate must be positive.")
        if self.n_fft < 32 or (self.n_fft & (self.n_fft - 1)) != 0:
            raise ValueError("n_fft must be a power of two >= 32.")
        if not (0 < self.hop_length < self.n_fft):
            raise ValueError("hop_length must satisfy 0 < hop_length < n_fft.")
        if self.n_bands < 4:
            raise ValueError("n_bands must be at least 4.")
        if not (0.0 <= self.f_min < max_f <= nyquist):
            raise ValueError("Frequency bounds must satisfy 0 <= f_min < f_max <= Nyquist.")
        if not (0.0 <= self.beta_floor < 1.0):
            raise ValueError("beta_floor must be in [0.0, 1.0).")
        if not (0.0 <= self.noise_alpha < 1.0) or not (0.0 <= self.gain_smooth < 1.0):
            raise ValueError("Smoothing coefficients must be in [0.0, 1.0).")


def build_erb_weight_matrix(cfg: ErbFilterBankConfig) -> tuple[np.ndarray, np.ndarray]:
    """Build triangular ERB filter bank weights (n_bands, n_bins) and bin-to-band projection."""
    nyquist = 0.5 * cfg.sample_rate
    f_hi = nyquist if cfg.f_max is None else cfg.f_max
    n_bins = cfg.n_fft // 2 + 1
    fft_freqs = np.linspace(0.0, nyquist, n_bins, dtype=np.float64)

    erb_lo = float(hz_to_erb(cfg.f_min))
    erb_hi = float(hz_to_erb(f_hi))
    erb_edges = np.linspace(erb_lo, erb_hi, cfg.n_bands + 2, dtype=np.float64)
    hz_edges = erb_to_hz(erb_edges)

    weights = np.zeros((cfg.n_bands, n_bins), dtype=np.float64)
    for b in range(cfg.n_bands):
        f_left, f_center, f_right = hz_edges[b], hz_edges[b + 1], hz_edges[b + 2]
        if f_center > f_left:
            rise = (fft_freqs - f_left) / (f_center - f_left)
            m_rise = (fft_freqs >= f_left) & (fft_freqs <= f_center)
            weights[b, m_rise] = rise[m_rise]
        if f_right > f_center:
            fall = (f_right - fft_freqs) / (f_right - f_center)
            m_fall = (fft_freqs > f_center) & (fft_freqs <= f_right)
            weights[b, m_fall] = np.maximum(weights[b, m_fall], fall[m_fall])

    band_sums = np.sum(weights, axis=1, keepdims=True)
    weights = np.where(band_sums > 1e-12, weights / np.maximum(band_sums, 1e-12), 0.0)

    w_sum_bins = np.sum(weights, axis=0, keepdims=True)
    proj = np.where(
        w_sum_bins > 1e-12,
        weights / np.maximum(w_sum_bins, 1e-12),
        1.0 / cfg.n_bands,
    ).T

    return np.ascontiguousarray(weights), np.ascontiguousarray(proj)


@njit(cache=True, fastmath=False)
def _multiband_subtract_frames(
    power_frames: np.ndarray,
    weights: np.ndarray,
    proj: np.ndarray,
    init_noise_power: np.ndarray,
    alpha_max: float,
    alpha_min: float,
    beta_floor: float,
    noise_alpha: float,
    gain_smooth: float,
) -> np.ndarray:
    """Compute per-frame, per-bin spectral gain matrix (n_frames, n_bins) using ERB bands."""
    n_frames, n_bins = power_frames.shape
    n_bands = weights.shape[0]
    eps = 1e-12

    noise_psd = init_noise_power.copy()
    prev_band_gain = np.ones(n_bands, dtype=np.float64)
    bin_gains = np.ones((n_frames, n_bins), dtype=np.float64)

    for t in range(n_frames):
        frame_energy = 0.0
        noise_energy = 0.0
        for k in range(n_bins):
            p_tk = power_frames[t, k]
            n_k = noise_psd[k]
            frame_energy += p_tk
            noise_energy += n_k

        snr_frame = frame_energy / (noise_energy + eps)
        update_weight = noise_alpha if snr_frame <= 2.5 else min(0.995, noise_alpha + 0.06)

        for k in range(n_bins):
            p_tk = power_frames[t, k]
            p_capped = p_tk if p_tk <= 4.0 * noise_psd[k] + eps else 4.0 * noise_psd[k] + eps
            noise_psd[k] = update_weight * noise_psd[k] + (1.0 - update_weight) * p_capped

        for b in range(n_bands):
            sig_b = 0.0
            noi_b = 0.0
            for k in range(n_bins):
                w_bk = weights[b, k]
                sig_b += w_bk * power_frames[t, k]
                noi_b += w_bk * noise_psd[k]

            noi_b_safe = noi_b + eps
            aposteriori_snr = sig_b / noi_b_safe
            snr_db = 10.0 * np.log10(max(aposteriori_snr, eps))

            norm_snr = (snr_db + 5.0) / 25.0
            if norm_snr < 0.0:
                norm_snr = 0.0
            elif norm_snr > 1.0:
                norm_snr = 1.0

            alpha_b = alpha_max - norm_snr * (alpha_max - alpha_min)
            sub_power = sig_b - alpha_b * noi_b
            floor_power = beta_floor * sig_b
            clean_b = sub_power if sub_power > floor_power else floor_power

            raw_gain = np.sqrt(max(clean_b, 0.0) / (sig_b + eps))
            if raw_gain > 1.0:
                raw_gain = 1.0
            elif raw_gain < beta_floor:
                raw_gain = beta_floor

            smooth_gain = gain_smooth * prev_band_gain[b] + (1.0 - gain_smooth) * raw_gain
            prev_band_gain[b] = smooth_gain

        for k in range(n_bins):
            g_k = 0.0
            for b in range(n_bands):
                g_k += proj[k, b] * prev_band_gain[b]
            bin_gains[t, k] = g_k

    return bin_gains


def process_erb_spectral_subtraction(
    audio: np.ndarray,
    cfg: ErbFilterBankConfig,
    noise_frames: int = 8,
) -> np.ndarray:
    """Run frame-based ERB multiband spectral subtraction on a 1D float audio signal."""
    x = np.asarray(audio, dtype=np.float64)
    if x.ndim != 1:
        raise ValueError("audio must be a 1D array.")
    if noise_frames < 1:
        raise ValueError("noise_frames must be >= 1.")
    if not np.all(np.isfinite(x)):
        raise ValueError("audio must contain only finite values.")

    if x.size == 0:
        return np.zeros(0, dtype=np.float64)

    win = np.hanning(cfg.n_fft).astype(np.float64)
    n_frames = 1 + max(0, (x.size + cfg.hop_length - 1) // cfg.hop_length)
    pad_len = (n_frames - 1) * cfg.hop_length + cfg.n_fft
    padded = np.zeros(pad_len, dtype=np.float64)
    padded[: x.size] = x

    frames = np.lib.stride_tricks.sliding_window_view(padded, cfg.n_fft)[:: cfg.hop_length]
    frames = np.ascontiguousarray(frames[:n_frames])
    n_frames = frames.shape[0]

    spectra = np.fft.rfft(frames * win[None, :], axis=1)
    power = np.abs(spectra) ** 2

    init_end = min(noise_frames, n_frames)
    init_noise = np.maximum(np.mean(power[:init_end], axis=0), 1e-12)

    weights, proj = build_erb_weight_matrix(cfg)
    gains = _multiband_subtract_frames(
        power_frames=power,
        weights=weights,
        proj=proj,
        init_noise_power=init_noise,
        alpha_max=cfg.alpha_max,
        alpha_min=cfg.alpha_min,
        beta_floor=cfg.beta_floor,
        noise_alpha=cfg.noise_alpha,
        gain_smooth=cfg.gain_smooth,
    )

    enhanced_frames = np.fft.irfft(spectra * gains, n=cfg.n_fft, axis=1) * win[None, :]

    out_buf = np.zeros(pad_len, dtype=np.float64)
    win_sq_sum = np.zeros(pad_len, dtype=np.float64)
    win_sq = win**2

    for t in range(n_frames):
        start = t * cfg.hop_length
        end = start + cfg.n_fft
        out_buf[start:end] += enhanced_frames[t]
        win_sq_sum[start:end] += win_sq

    nonzero = win_sq_sum > 1e-8
    out_buf[nonzero] /= win_sq_sum[nonzero]
    return out_buf[: x.size]
