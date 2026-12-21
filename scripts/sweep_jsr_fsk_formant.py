from __future__ import annotations

import argparse
import csv
from pathlib import Path
from typing import cast

import numpy as np

from src.audio.fsk_formant_jam_sim import (
    CovertChannelConfig,
    apply_channel_and_jamming,
    apply_narrowband_gated_notch,
    apply_notch_filter,
    demodulate_and_detect_jamming,
    modulate_bits,
)


def run_jsr_sweep(
    payload: np.ndarray,
    jsr_db_values: list[float],
    jam_types: list[str],
    mode: str = "fsk",
    snr_db: float = 15.0,
    jam_ratio_threshold: float = 2.2,
    n_trials: int = 25,
    base_seed: int = 101,
    notch_hz: float | None = None,
    notch_half_bw_hz: float = 40.0,
    gated_notch: bool = False,
) -> list[dict[str, object]]:
    """Measure mean BER and mean jamming detection rate using a clean pre-jam baseline."""
    if n_trials < 1:
        raise ValueError("n_trials must be >= 1.")

    results: list[dict[str, object]] = []
    for jam_type in jam_types:
        for jsr_db in jsr_db_values:
            bers: list[float] = []
            det_rates: list[float] = []
            pre_det_rates: list[float] = []
            engaged_flags: list[float] = []
            for trial in range(n_trials):
                trial_seed = base_seed + trial
                clean_cfg = CovertChannelConfig(
                    mode=mode,
                    snr_db=snr_db,
                    jam_type="none",
                    jam_jsr_db=jsr_db,
                    jam_ratio_threshold=jam_ratio_threshold,
                    seed=trial_seed,
                )
                jam_cfg = CovertChannelConfig(
                    mode=mode,
                    snr_db=snr_db,
                    jam_type=jam_type,
                    jam_jsr_db=jsr_db,
                    jam_ratio_threshold=jam_ratio_threshold,
                    seed=trial_seed,
                )
                tx = modulate_bits(payload, jam_cfg)
                raw_baseline = apply_channel_and_jamming(tx, clean_cfg)
                rx = apply_channel_and_jamming(tx, jam_cfg)

                pre_report = demodulate_and_detect_jamming(
                    rx_signal=rx,
                    cfg=jam_cfg,
                    n_bits=payload.size,
                    reference_bits=payload,
                    baseline_signal=raw_baseline,
                )
                pre_det_rates.append(float(cast(float, pre_report["jam_fraction"])))

                rx_baseline = raw_baseline
                engaged = False
                if gated_notch:
                    target_hz = notch_hz if notch_hz is not None else 980.0
                    rx_gated, diag = apply_narrowband_gated_notch(
                        rx_signal=rx,
                        baseline_signal=raw_baseline,
                        sample_rate=jam_cfg.sample_rate,
                        notch_hz=target_hz,
                        half_bw_hz=notch_half_bw_hz,
                    )
                    engaged = bool(diag["notch_engaged"])
                    if engaged:
                        rx_baseline = apply_notch_filter(
                            raw_baseline,
                            sample_rate=jam_cfg.sample_rate,
                            notch_hz=target_hz,
                            half_bw_hz=notch_half_bw_hz,
                        )
                        rx = rx_gated
                elif notch_hz is not None:
                    engaged = True
                    rx_baseline = apply_notch_filter(
                        raw_baseline,
                        sample_rate=jam_cfg.sample_rate,
                        notch_hz=notch_hz,
                        half_bw_hz=notch_half_bw_hz,
                    )
                    rx = apply_notch_filter(
                        rx,
                        sample_rate=jam_cfg.sample_rate,
                        notch_hz=notch_hz,
                        half_bw_hz=notch_half_bw_hz,
                    )

                engaged_flags.append(float(engaged))
                report = demodulate_and_detect_jamming(
                    rx_signal=rx,
                    cfg=jam_cfg,
                    n_bits=payload.size,
                    reference_bits=payload,
                    baseline_signal=rx_baseline,
                )
                ber_val = report["ber"]
                assert isinstance(ber_val, float)
                bers.append(ber_val)
                det_rates.append(float(cast(float, report["jam_fraction"])))

            results.append(
                {
                    "mode": mode,
                    "jam_type": jam_type,
                    "snr_db": snr_db,
                    "jsr_db": jsr_db,
                    "n_trials": n_trials,
                    "mean_ber": round(float(np.mean(bers)), 6),
                    "std_ber": round(float(np.std(bers)), 6),
                    "mean_jam_detection_rate": round(float(np.mean(det_rates)), 6),
                    "pre_notch_jam_rate": round(float(np.mean(pre_det_rates)), 6),
                    "notch_engaged_rate": round(float(np.mean(engaged_flags)), 6),
                }
            )
    return results


def write_sweep_csv(rows: list[dict[str, object]], out_csv: Path) -> None:
    path = Path(out_csv)
    path.parent.mkdir(parents=True, exist_ok=True)
    fieldnames = [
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
    with path.open("w", newline="", encoding="utf-8") as fh:
        writer = csv.DictWriter(fh, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)


def main() -> None:
    parser = argparse.ArgumentParser(description="Sweep JSR levels for FSK/formant channel & jammer.")
    parser.add_argument("--mode", choices=["fsk", "formant"], default="fsk")
    parser.add_argument("--snr-db", type=float, default=15.0)
    parser.add_argument("--jam-ratio-threshold", type=float, default=2.2)
    parser.add_argument("--trials", type=int, default=25)
    parser.add_argument("--seed", type=int, default=101)
    parser.add_argument(
        "--notch-hz",
        type=float,
        default=None,
        help="Optional center frequency (Hz) for raised-cosine FFT notch filter.",
    )
    parser.add_argument(
        "--notch-half-bw",
        type=float,
        default=40.0,
        help="Half-bandwidth (Hz) of the raised-cosine notch filter.",
    )
    parser.add_argument(
        "--gated-notch",
        action="store_true",
        help="Enable narrowband jamming detection to gate the notch filter.",
    )
    parser.add_argument(
        "--jsr-levels",
        type=float,
        nargs="+",
        default=[-6.0, 0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0],
    )
    parser.add_argument(
        "--jam-types",
        nargs="+",
        default=["broadband", "narrowband", "burst"],
    )
    parser.add_argument(
        "--output-csv",
        type=Path,
        default=Path("/Users/Wonderland/Wonderland/outputs/wonderland_jsr_sweep.csv"),
    )
    args = parser.parse_args()

    payload = np.array([1, 0, 1, 1, 0, 0, 1, 0, 1, 1, 0, 1, 0, 0, 1, 1], dtype=np.int64)
    rows = run_jsr_sweep(
        payload=payload,
        jsr_db_values=args.jsr_levels,
        jam_types=args.jam_types,
        mode=args.mode,
        snr_db=args.snr_db,
        jam_ratio_threshold=args.jam_ratio_threshold,
        n_trials=args.trials,
        base_seed=args.seed,
        notch_hz=args.notch_hz,
        notch_half_bw_hz=args.notch_half_bw,
        gated_notch=args.gated_notch,
    )
    write_sweep_csv(rows, args.output_csv)
    for row in rows:
        print(row)


if __name__ == "__main__":
    main()
