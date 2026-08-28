#!/usr/bin/env python3
"""Demo: WAMIT frc.5p + OpenFAST 3.5 .out -> single panel pressure history."""

from __future__ import annotations

import argparse
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
import yaml

from read_openfast_out import read_openfast_out
from read_wamit_5p import read_wamit_5p
from read_wamit_pnl import read_wamit_pnl
from reconstruct_panel_pressure_fft import reconstruct_panel_pressure_fft


def main() -> None:
    parser = argparse.ArgumentParser(description="Single-panel FFT pressure reconstruction")
    parser.add_argument(
        "--config",
        default=str(Path(__file__).with_name("config_example.yaml")),
    )
    args = parser.parse_args()

    cfg_path = Path(args.config)
    with open(cfg_path, encoding="utf-8") as f:
        cfg = yaml.safe_load(f)

    base = cfg_path.parent
    w5_path = (base / cfg["wamit_5p"]).resolve()
    pnl_path = (base / cfg["wamit_pnl"]).resolve()
    of_path = (base / cfg["openfast_out"]).resolve()

    for p in (w5_path, pnl_path, of_path):
        if not p.is_file():
            raise FileNotFoundError(f"Missing input: {p}")

    pnl = read_wamit_pnl(pnl_path)
    w5 = read_wamit_5p(w5_path)

    ch = cfg["channels"]
    required = [ch["time"], ch["wave"], *ch["motion"]]
    of = read_openfast_out(of_path, required)

    panel_k = int(cfg["panel_k"])
    result = reconstruct_panel_pressure_fft(w5, of, cfg, panel_k)

    hits = np.where(pnl.K == panel_k)[0]
    if len(hits):
        idx = int(hits[0])
        print(
            f"Panel K={panel_k}  centroid=({pnl.xct[idx]:.2f}, {pnl.yct[idx]:.2f}, "
            f"{pnl.zct[idx]:.2f}) m  area={pnl.area[idx]:.3f} m^2"
        )

    fig, ax = plt.subplots(figsize=(10, 4))
    ax.plot(result.time, result.p_diff / 1e3, label="Diffraction")
    ax.plot(result.time, result.p_rad / 1e3, label="Radiation")
    ax.plot(result.time, result.p_total / 1e3, lw=1.5, label="Total")
    ax.set_xlabel("Time [s]")
    ax.set_ylabel("Pressure [kPa]")
    ax.set_title(f"Panel K={panel_k}, beta={cfg['wave_beta']} deg")
    ax.legend()
    ax.grid(True, alpha=0.3)
    fig.tight_layout()
    out_png = base / f"panel_{panel_k}_pressure.png"
    fig.savefig(out_png, dpi=150)
    print(f"Peak |p| = {np.max(np.abs(result.p_total))/1e3:.2f} kPa")
    print(f"Plot saved: {out_png}")


if __name__ == "__main__":
    main()
