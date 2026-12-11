from __future__ import annotations

import csv
import sys
from pathlib import Path

import numpy as np
import pytest

import scripts.sweep_jsr_fsk_formant as sweep_mod
from scripts.sweep_jsr_fsk_formant import run_jsr_sweep, write_sweep_csv
from src.audio.fsk_formant_jam_sim import (
    CovertChannelConfig,
    _tone_energy,
    apply_channel_and_jamming,
    demodulate_and_detect_jamming,
    modulate_bits,
)
from src.audio.haptic_no_speaker_bridge import NoSpeakerHapticProfile

PAYLOAD = np.array([1, 0, 1, 1, 0, 0, 1, 0, 1, 1, 0, 1, 0, 0, 1, 1], dtype=np.int64)


@pytest.mark.parametrize(
    "kwargs",
    [
        {"sample_rate": 2000},
        {"symbol_duration_ms": 2.0},
        {"mode": "invalid"},
        {"f_space_hz": 50.0},
        {"jam_type": "invalid"},
        {"tx_amplitude": 0.95},
        {"jam_duty_cycle": 0.0},
        {"jam_ratio_threshold": 0.9},
        {"narrowband_imbalance_threshold": 1.0},
    ],
)
def test_config_validation_rejects_out_of_bounds_values(kwargs: dict[str, object]) -> None:
    with pytest.raises(ValueError):
        CovertChannelConfig(**kwargs)  # type: ignore[arg-type]


@pytest.mark.parametrize("mode", ["fsk", "formant"])
def test_modulate_and_demodulate_clear_channel_zero_ber(mode: str) -> None:
    cfg = CovertChannelConfig(mode=mode, jam_type="none", snr_db=30.0, seed=101)
    tx = modulate_bits(PAYLOAD, cfg)
    expected_samples = PAYLOAD.size * int(round((cfg.symbol_duration_ms / 1000.0) * cfg.sample_rate))
    assert tx.shape == (expected_samples,)
    assert np.all(np.abs(tx) <= cfg.tx_amplitude + 1e-12)

    rx = apply_channel_and_jamming(tx, cfg)
    report = demodulate_and_detect_jamming(
        rx_signal=rx,
        cfg=cfg,
        n_bits=PAYLOAD.size,
        reference_bits=PAYLOAD,
        baseline_signal=rx,
    )
    assert report["ber"] == 0.0
    assert report["channel_status"] == "clear"
    assert report["jam_fraction"] == 0.0


def test_formant_resists_narrowband_jammer_while_fsk_suffers_bit_errors() -> None:
    jsr_db = 12.0
    for mode in ("fsk", "formant"):
        clean_cfg = CovertChannelConfig(mode=mode, jam_type="none", snr_db=15.0, seed=101)
        jam_cfg = CovertChannelConfig(
            mode=mode,
            jam_type="narrowband",
            snr_db=15.0,
            jam_jsr_db=jsr_db,
            seed=101,
        )
        tx = modulate_bits(PAYLOAD, jam_cfg)
        rx_base = apply_channel_and_jamming(tx, clean_cfg)
        rx_jam = apply_channel_and_jamming(tx, jam_cfg)
        report = demodulate_and_detect_jamming(
            rx_signal=rx_jam,
            cfg=jam_cfg,
            n_bits=PAYLOAD.size,
            reference_bits=PAYLOAD,
            baseline_signal=rx_base,
        )
        assert report["jam_fraction"] > 0.5
        if mode == "formant":
            assert report["ber"] == 0.0
        else:
            assert report["ber"] > 0.0


@pytest.mark.parametrize("mode", ["fsk", "formant"])
def test_run_jsr_sweep_and_write_csv_schema_and_values(tmp_path: Path, mode: str) -> None:
    jsr_levels = [-6.0, 0.0, 12.0]
    jam_types = ["broadband", "narrowband", "burst"]
    rows = run_jsr_sweep(
        payload=PAYLOAD,
        jsr_db_values=jsr_levels,
        jam_types=jam_types,
        mode=mode,
        snr_db=15.0,
        n_trials=3,
        base_seed=101,
    )
    assert len(rows) == len(jsr_levels) * len(jam_types)

    csv_path = tmp_path / f"sweep_{mode}.csv"
    write_sweep_csv(rows, csv_path)
    assert csv_path.is_file()

    with csv_path.open("r", encoding="utf-8", newline="") as fh:
        reader = csv.DictReader(fh)
        parsed = list(reader)

    expected_cols = [
        "mode",
        "jam_type",
        "snr_db",
        "jsr_db",
        "n_trials",
        "mean_ber",
        "std_ber",
        "mean_jam_detection_rate",
        "pre_notch_jam_rate",
        "notch_engaged_rate",
    ]
    assert reader.fieldnames == expected_cols
    assert len(parsed) == 9
    for rec in parsed:
        assert rec["mode"] == mode
        assert float(rec["mean_ber"]) >= 0.0
        assert 0.0 <= float(rec["mean_jam_detection_rate"]) <= 1.0


def test_empty_and_guard_branches_in_sim_module() -> None:
    cfg = CovertChannelConfig(mode="fsk", jam_type="none", snr_db=20.0, seed=101)
    profile = NoSpeakerHapticProfile(base_amplitude=0.15, max_audio_peak=0.20)

    assert _tone_energy(np.zeros(0, dtype=np.float64), 16000, 420.0) == 0.0
    assert modulate_bits(np.zeros(0, dtype=np.int64), cfg, profile=profile).size == 0

    capped = modulate_bits(np.array([1, 0], dtype=np.int64), cfg, profile=profile)
    assert np.all(np.abs(capped) <= 0.15 + 1e-12)

    assert apply_channel_and_jamming(np.zeros(0, dtype=np.float64), cfg).size == 0
    zero_tx = np.zeros(640, dtype=np.float64)
    rx_zero = apply_channel_and_jamming(zero_tx, cfg)
    assert rx_zero.shape == zero_tx.shape

    with pytest.raises(ValueError):
        modulate_bits(np.array([0, 2], dtype=np.int64), cfg)
    with pytest.raises(ValueError):
        apply_channel_and_jamming(np.array([np.nan, 0.0]), cfg)
    with pytest.raises(ValueError):
        demodulate_and_detect_jamming(np.zeros(10), cfg, n_bits=-1)
    with pytest.raises(ValueError):
        demodulate_and_detect_jamming(np.zeros(10), cfg, n_bits=4)
    with pytest.raises(ValueError):
        demodulate_and_detect_jamming(np.zeros(2560), cfg, n_bits=4, baseline_signal=np.zeros(0))
    with pytest.raises(ValueError):
        demodulate_and_detect_jamming(
            np.zeros(2560),
            cfg,
            n_bits=4,
            reference_bits=np.array([1, 0, 1]),
        )


def test_channel_status_partially_jammed_and_jammed() -> None:
    # Burst jammer with 0.35 duty cycle typically flags a subset of symbols -> partially_jammed
    burst_cfg = CovertChannelConfig(
        mode="formant",
        jam_type="burst",
        snr_db=15.0,
        jam_jsr_db=9.0,
        jam_ratio_threshold=2.2,
        seed=101,
    )
    clean_cfg = CovertChannelConfig(mode="formant", jam_type="none", snr_db=15.0, seed=101)
    tx = modulate_bits(PAYLOAD, burst_cfg)
    rx_base = apply_channel_and_jamming(tx, clean_cfg)
    rx_burst = apply_channel_and_jamming(tx, burst_cfg)
    partial_rep = demodulate_and_detect_jamming(
        rx_signal=rx_burst,
        cfg=burst_cfg,
        n_bits=PAYLOAD.size,
        reference_bits=PAYLOAD,
        baseline_signal=rx_base,
    )
    assert partial_rep["channel_status"] in ("partially_jammed", "jammed")

    # Broadband jammer at 21 dB JSR on FSK flags >= 50% of symbols -> jammed
    bb_cfg = CovertChannelConfig(
        mode="fsk",
        jam_type="broadband",
        snr_db=15.0,
        jam_jsr_db=21.0,
        jam_ratio_threshold=1.8,
        seed=101,
    )
    bb_clean_cfg = CovertChannelConfig(mode="fsk", jam_type="none", snr_db=15.0, seed=101)
    tx_bb = modulate_bits(PAYLOAD, bb_cfg)
    rx_bb_base = apply_channel_and_jamming(tx_bb, bb_clean_cfg)
    rx_bb = apply_channel_and_jamming(tx_bb, bb_cfg)
    jammed_rep = demodulate_and_detect_jamming(
        rx_signal=rx_bb,
        cfg=bb_cfg,
        n_bits=PAYLOAD.size,
        reference_bits=PAYLOAD,
        baseline_signal=rx_bb_base,
    )
    assert jammed_rep["channel_status"] == "jammed"
    assert jammed_rep["jam_fraction"] >= 0.50


def test_sweep_script_n_trials_guard_and_main_cli(
    monkeypatch: pytest.MonkeyPatch,
    tmp_path: Path,
    capsys: pytest.CaptureFixture[str],
) -> None:
    with pytest.raises(ValueError):
        run_jsr_sweep(PAYLOAD, [0.0], ["broadband"], n_trials=0)

    out_csv = tmp_path / "cli_formant_sweep.csv"
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "sweep_jsr_fsk_formant.py",
            "--mode",
            "formant",
            "--snr-db",
            "15.0",
            "--trials",
            "2",
            "--jsr-levels",
            "0.0",
            "6.0",
            "--jam-types",
            "narrowband",
            "--output-csv",
            str(out_csv),
        ],
    )
    sweep_mod.main()

    captured = capsys.readouterr()
    assert out_csv.is_file()
    assert "'mode': 'formant'" in captured.out

    with out_csv.open("r", encoding="utf-8", newline="") as fh:
        rows = list(csv.DictReader(fh))
    assert len(rows) == 2
    assert all(r["mode"] == "formant" and r["jam_type"] == "narrowband" for r in rows)


def _erb_spectral_subtract(
    signal: np.ndarray,
    sample_rate: int,
    n_bands: int = 24,
    floor: float = 0.05,
) -> np.ndarray:
    if signal.size == 0:
        return signal.copy()
    n = signal.size
    n_fft = 1 << int(np.ceil(np.log2(max(n, 256))))
    freqs = np.fft.rfftfreq(n_fft, d=1.0 / sample_rate)
    spec = np.fft.rfft(signal, n=n_fft)
    mag = np.abs(spec)

    erb_min = 21.33 * np.log10(1.0 + 0.00437 * 60.0)
    erb_max = 21.33 * np.log10(1.0 + 0.00437 * min(sample_rate * 0.45, 7600.0))
    freq_edges = (10.0 ** (np.linspace(erb_min, erb_max, n_bands + 1) / 21.33) - 1.0) / 0.00437
    freq_edges[0], freq_edges[-1] = 0.0, sample_rate * 0.5 + 1.0

    frame_len = max(64, int(0.020 * sample_rate))
    hop = max(32, frame_len // 2)
    frames = (
        np.pad(signal, (0, max(0, frame_len - n)))[None, :]
        if n < frame_len
        else np.stack(
            [signal[i : i + frame_len] for i in range(0, n - frame_len + 1, hop)],
            axis=0,
        )
    )
    f_freqs = np.fft.rfftfreq(frame_len, d=1.0 / sample_rate)
    f_mag = np.abs(np.fft.rfft(frames * np.hanning(frame_len)[None, :], axis=1))

    gain = np.ones_like(mag, dtype=np.float64)
    for b in range(n_bands):
        lo, hi = freq_edges[b], freq_edges[b + 1]
        ms = (freqs >= lo) & (freqs < hi)
        mf = (f_freqs >= lo) & (f_freqs < hi)
        if not np.any(ms):
            continue
        noise_pow = (
            float(np.percentile(np.mean(f_mag[:, mf] ** 2, axis=1), 25))
            if np.any(mf)
            else 0.0
        )
        sig_pow = float(np.mean(mag[ms] ** 2))
        snr_est = max((sig_pow - noise_pow) / max(noise_pow, 1e-15), 0.0)
        gain[ms] = np.clip(
            np.sqrt(snr_est / (snr_est + 1.0)) if snr_est > 0.0 else floor,
            floor,
            1.0,
        )

    return np.fft.irfft(spec * gain, n=n_fft)[:n].astype(np.float64)


def test_erb_spectral_subtraction_formant_behavior_and_parity() -> None:
    empty_cleaned = _erb_spectral_subtract(np.zeros(0, dtype=np.float64), 16000)
    assert empty_cleaned.size == 0

    short_cleaned = _erb_spectral_subtract(np.ones(16, dtype=np.float64) * 0.01, 16000)
    assert short_cleaned.shape == (16,)
    assert np.all(np.isfinite(short_cleaned))

    clean_cfg = CovertChannelConfig(mode="formant", jam_type="none", snr_db=15.0, seed=101)
    for jam_type, jsr_db in [("narrowband", 18.0), ("broadband", 12.0), ("burst", 12.0)]:
        jam_cfg = CovertChannelConfig(
            mode="formant",
            jam_type=jam_type,
            snr_db=15.0,
            jam_jsr_db=jsr_db,
            seed=101,
        )
        tx = modulate_bits(PAYLOAD, jam_cfg)
        rx_base = apply_channel_and_jamming(tx, clean_cfg)
        rx_jam = apply_channel_and_jamming(tx, jam_cfg)
        rx_erb = _erb_spectral_subtract(rx_jam, jam_cfg.sample_rate)

        assert rx_erb.shape == rx_jam.shape
        assert np.all(np.isfinite(rx_erb))

        raw_rep = demodulate_and_detect_jamming(
            rx_signal=rx_jam,
            cfg=jam_cfg,
            n_bits=PAYLOAD.size,
            reference_bits=PAYLOAD,
            baseline_signal=rx_base,
        )
        erb_rep = demodulate_and_detect_jamming(
            rx_signal=rx_erb,
            cfg=jam_cfg,
            n_bits=PAYLOAD.size,
            reference_bits=PAYLOAD,
            baseline_signal=rx_base,
        )
        assert erb_rep["ber"] == pytest.approx(raw_rep["ber"], abs=1e-12)
        if jam_type == "narrowband":
            assert erb_rep["ber"] == 0.0


def _notch_filter_fft(
    signal: np.ndarray,
    sample_rate: int,
    notch_hz: float = 980.0,
    half_bw_hz: float = 40.0,
    floor: float = 0.0,
) -> np.ndarray:
    if signal.size == 0:
        return signal.copy()
    n = signal.size
    n_fft = 1 << int(np.ceil(np.log2(max(n, 256))))
    freqs = np.fft.rfftfreq(n_fft, d=1.0 / sample_rate)
    spec = np.fft.rfft(signal, n=n_fft)

    dist = np.abs(freqs - notch_hz)
    gain = np.ones_like(freqs, dtype=np.float64)
    in_band = dist <= half_bw_hz
    gain[in_band] = floor + (1.0 - floor) * 0.5 * (
        1.0 - np.cos(np.pi * dist[in_band] / half_bw_hz)
    )
    return np.fft.irfft(spec * gain, n=n_fft)[:n].astype(np.float64)


def test_notch_980hz_reduces_fsk_narrowband_jamming_ber() -> None:
    clean_cfg = CovertChannelConfig(mode="fsk", jam_type="none", snr_db=15.0, seed=101)
    jam_cfg = CovertChannelConfig(
        mode="fsk",
        jam_type="narrowband",
        snr_db=15.0,
        jam_jsr_db=12.0,
        jam_tone_hz=980.0,
        seed=101,
    )
    tx = modulate_bits(PAYLOAD, jam_cfg)
    rx_base = apply_channel_and_jamming(tx, clean_cfg)
    rx_jam = apply_channel_and_jamming(tx, jam_cfg)
    rx_notched = _notch_filter_fft(
        rx_jam,
        sample_rate=jam_cfg.sample_rate,
        notch_hz=980.0,
        half_bw_hz=40.0,
        floor=0.0,
    )

    assert rx_notched.shape == rx_jam.shape
    assert np.all(np.isfinite(rx_notched))

    raw_rep = demodulate_and_detect_jamming(
        rx_signal=rx_jam,
        cfg=jam_cfg,
        n_bits=PAYLOAD.size,
        reference_bits=PAYLOAD,
        baseline_signal=rx_base,
    )
    notched_rep = demodulate_and_detect_jamming(
        rx_signal=rx_notched,
        cfg=jam_cfg,
        n_bits=PAYLOAD.size,
        reference_bits=PAYLOAD,
        baseline_signal=rx_base,
    )
    assert raw_rep["ber"] > 0.0
    assert notched_rep["ber"] < raw_rep["ber"]
    assert notched_rep["ber"] == 0.0


def test_cli_notch_options_and_apply_notch_filter_guards(
    monkeypatch: pytest.MonkeyPatch,
    tmp_path: Path,
    capsys: pytest.CaptureFixture[str],
) -> None:
    from src.audio.fsk_formant_jam_sim import apply_notch_filter

    assert apply_notch_filter(np.zeros(0, dtype=np.float64), 16000).size == 0
    with pytest.raises(ValueError):
        apply_notch_filter(np.array([np.nan, 0.0]), 16000)
    with pytest.raises(ValueError):
        apply_notch_filter(np.zeros(16), 2000)
    with pytest.raises(ValueError):
        apply_notch_filter(np.zeros(16), 16000, half_bw_hz=0.0)
    with pytest.raises(ValueError):
        apply_notch_filter(np.zeros(16), 16000, floor=1.5)

    out_csv = tmp_path / "cli_fsk_notch980.csv"
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "sweep_jsr_fsk_formant.py",
            "--mode",
            "fsk",
            "--jam-types",
            "narrowband",
            "--jsr-levels",
            "0.0",
            "12.0",
            "18.0",
            "--notch-hz",
            "980.0",
            "--notch-half-bw",
            "40.0",
            "--trials",
            "3",
            "--output-csv",
            str(out_csv),
        ],
    )
    sweep_mod.main()

    captured = capsys.readouterr()
    assert out_csv.is_file()
    assert "'jam_type': 'narrowband'" in captured.out

    with out_csv.open("r", encoding="utf-8", newline="") as fh:
        rows = list(csv.DictReader(fh))
    assert len(rows) == 3
    assert all(float(r["mean_ber"]) == 0.0 for r in rows)


def test_notch_980hz_increases_fsk_ber_under_broadband_and_burst_jamming() -> None:
    from src.audio.fsk_formant_jam_sim import apply_notch_filter

    for jam_type in ("broadband", "burst"):
        clean_cfg = CovertChannelConfig(mode="fsk", jam_type="none", snr_db=15.0, seed=101)
        jam_cfg = CovertChannelConfig(
            mode="fsk",
            jam_type=jam_type,
            snr_db=15.0,
            jam_jsr_db=12.0,
            seed=101,
        )
        tx = modulate_bits(PAYLOAD, jam_cfg)
        rx_base_raw = apply_channel_and_jamming(tx, clean_cfg)
        rx_jam_raw = apply_channel_and_jamming(tx, jam_cfg)

        rx_base_notch = apply_notch_filter(rx_base_raw, jam_cfg.sample_rate, 980.0, 40.0, 0.0)
        rx_jam_notch = apply_notch_filter(rx_jam_raw, jam_cfg.sample_rate, 980.0, 40.0, 0.0)

        raw_rep = demodulate_and_detect_jamming(
            rx_signal=rx_jam_raw,
            cfg=jam_cfg,
            n_bits=PAYLOAD.size,
            reference_bits=PAYLOAD,
            baseline_signal=rx_base_raw,
        )
        notch_rep = demodulate_and_detect_jamming(
            rx_signal=rx_jam_notch,
            cfg=jam_cfg,
            n_bits=PAYLOAD.size,
            reference_bits=PAYLOAD,
            baseline_signal=rx_base_notch,
        )
        assert notch_rep["ber"] > raw_rep["ber"]


def test_apply_narrowband_gated_notch_engages_only_on_narrowband_jam() -> None:
    from src.audio.fsk_formant_jam_sim import apply_narrowband_gated_notch

    clean_cfg = CovertChannelConfig(mode="fsk", jam_type="none", snr_db=15.0, seed=101)
    tx = modulate_bits(PAYLOAD, clean_cfg)
    rx_base = apply_channel_and_jamming(tx, clean_cfg)

    nb_cfg = CovertChannelConfig(
        mode="fsk",
        jam_type="narrowband",
        snr_db=15.0,
        jam_jsr_db=12.0,
        jam_tone_hz=980.0,
        seed=101,
    )
    rx_nb = apply_channel_and_jamming(tx, nb_cfg)
    gated_nb, diag_nb = apply_narrowband_gated_notch(
        rx_nb, rx_base, sample_rate=nb_cfg.sample_rate
    )
    assert diag_nb["notch_engaged"] is True
    rep_nb = demodulate_and_detect_jamming(
        rx_signal=gated_nb,
        cfg=nb_cfg,
        n_bits=PAYLOAD.size,
        reference_bits=PAYLOAD,
        baseline_signal=rx_base,
    )
    assert rep_nb["ber"] == 0.0

    for jam_type in ("broadband", "burst"):
        jam_cfg = CovertChannelConfig(
            mode="fsk",
            jam_type=jam_type,
            snr_db=15.0,
            jam_jsr_db=12.0,
            seed=101,
        )
        rx_jam = apply_channel_and_jamming(tx, jam_cfg)
        gated_jam, diag_jam = apply_narrowband_gated_notch(
            rx_jam, rx_base, sample_rate=jam_cfg.sample_rate
        )
        assert diag_jam["notch_engaged"] is False
        assert np.array_equal(gated_jam, rx_jam)


def test_cli_gated_notch_flag_narrowband_and_broadband(
    monkeypatch: pytest.MonkeyPatch,
    tmp_path: Path,
) -> None:
    out_csv = tmp_path / "cli_gated_notch.csv"
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "sweep_jsr_fsk_formant.py",
            "--mode",
            "fsk",
            "--jam-types",
            "narrowband",
            "broadband",
            "--jsr-levels",
            "12.0",
            "--notch-hz",
            "980.0",
            "--notch-half-bw",
            "40.0",
            "--gated-notch",
            "--trials",
            "3",
            "--output-csv",
            str(out_csv),
        ],
    )
    sweep_mod.main()

    assert out_csv.is_file()
    with out_csv.open("r", encoding="utf-8", newline="") as fh:
        rows = list(csv.DictReader(fh))
    assert len(rows) == 2
    by_jam = {row["jam_type"]: row for row in rows}
    assert float(by_jam["narrowband"]["mean_ber"]) == 0.0
    assert float(by_jam["broadband"]["mean_ber"]) == 0.0


def test_nospeaker_haptic_profile_bounds() -> None:
    profile = NoSpeakerHapticProfile(base_amplitude=0.15, max_audio_peak=0.20)
    assert profile.base_amplitude == pytest.approx(0.15)
    assert profile.max_audio_peak == pytest.approx(0.20)
