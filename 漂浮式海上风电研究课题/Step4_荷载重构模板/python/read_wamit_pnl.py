"""Read WAMIT gdf.pnl panel geometry (IPNLBPT=0)."""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

import numpy as np


@dataclass
class WamitPanelGeometry:
    K: np.ndarray
    M: np.ndarray
    xct: np.ndarray
    yct: np.ndarray
    zct: np.ndarray
    area: np.ndarray
    nx: np.ndarray
    ny: np.ndarray
    nz: np.ndarray
    rxn: np.ndarray
    ryn: np.ndarray
    rzn: np.ndarray


def read_wamit_pnl(path: str | Path) -> WamitPanelGeometry:
    """Parse gdf.pnl: M K XCT YCT ZCT AREA nx ny nz rxn ryn rzn."""
    rows = []
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("!"):
                continue
            vals = [float(x) for x in line.split()]
            if len(vals) >= 12:
                rows.append(vals[:12])

    if not rows:
        raise ValueError(f"No panel records found in {path}")

    arr = np.array(rows)
    order = np.argsort(arr[:, 1].astype(int))
    arr = arr[order]

    return WamitPanelGeometry(
        M=arr[:, 0],
        K=arr[:, 1],
        xct=arr[:, 2],
        yct=arr[:, 3],
        zct=arr[:, 4],
        area=arr[:, 5],
        nx=arr[:, 6],
        ny=arr[:, 7],
        nz=arr[:, 8],
        rxn=arr[:, 9],
        ryn=arr[:, 10],
        rzn=arr[:, 11],
    )
