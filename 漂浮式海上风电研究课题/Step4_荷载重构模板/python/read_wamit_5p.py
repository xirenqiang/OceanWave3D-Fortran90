"""Parse WAMIT frc.5p with INUMOPT5=1 (radiation / diffraction separated)."""

from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path

import numpy as np


@dataclass
class Wamit5p:
    period: np.ndarray
    beta: np.ndarray
    n_modes: int
    rad_per: np.ndarray = field(default_factory=lambda: np.array([]))
    rad_m: np.ndarray = field(default_factory=lambda: np.array([]))
    rad_k: np.ndarray = field(default_factory=lambda: np.array([]))
    rad_h: np.ndarray = field(default_factory=lambda: np.array([]))
    diff_per: np.ndarray = field(default_factory=lambda: np.array([]))
    diff_beta: np.ndarray = field(default_factory=lambda: np.array([]))
    diff_m: np.ndarray = field(default_factory=lambda: np.array([]))
    diff_k: np.ndarray = field(default_factory=lambda: np.array([]))
    diff_h: np.ndarray = field(default_factory=lambda: np.array([]))


def read_wamit_5p(path: str | Path, n_modes: int = 6) -> Wamit5p:
    """
    Radiation line:  PER M K Re1 Im1 ... Re6 Im6
    Diffraction line: PER BETA M K ReD ImD
    """
    path = Path(path)
    periods: set[float] = set()
    betas: set[float] = set()

    rad_per, rad_m, rad_k, rad_h = [], [], [], []
    diff_per, diff_beta, diff_m, diff_k, diff_h = [], [], [], [], []

    with open(path, encoding="utf-8", errors="replace") as f:
        for line_no, line in enumerate(f, 1):
            line = line.strip()
            if not line:
                continue
            vals = [float(x) for x in line.split()]

            if len(vals) == 6:
                per, beta, m, k, re_d, im_d = vals
                diff_per.append(per)
                diff_beta.append(beta)
                diff_m.append(m)
                diff_k.append(k)
                diff_h.append(complex(re_d, im_d))
                periods.add(per)
                betas.add(beta)
                continue

            if len(vals) == 3 + 2 * n_modes:
                per, m, k = vals[0], vals[1], vals[2]
                pairs = np.array(vals[3:]).reshape(n_modes, 2)
                h_modes = pairs[:, 0] + 1j * pairs[:, 1]
                rad_per.append(per)
                rad_m.append(m)
                rad_k.append(k)
                rad_h.append(h_modes)
                periods.add(per)
                continue

            if len(vals) == 8:
                import warnings

                warnings.warn(
                    f"Line {line_no}: INUMOPT5=0 format. Set INUMOPT5=1 in config.wam.",
                    stacklevel=2,
                )

    if not rad_h and not diff_h:
        raise ValueError(f"No parseable records in {path}")

    return Wamit5p(
        period=np.array(sorted(periods)),
        beta=np.array(sorted(betas)),
        n_modes=n_modes,
        rad_per=np.array(rad_per),
        rad_m=np.array(rad_m),
        rad_k=np.array(rad_k),
        rad_h=np.vstack(rad_h) if rad_h else np.empty((0, n_modes)),
        diff_per=np.array(diff_per),
        diff_beta=np.array(diff_beta),
        diff_m=np.array(diff_m),
        diff_k=np.array(diff_k),
        diff_h=np.array(diff_h),
    )
