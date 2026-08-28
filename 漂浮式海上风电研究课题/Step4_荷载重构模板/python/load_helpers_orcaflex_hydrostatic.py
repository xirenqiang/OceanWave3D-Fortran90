"""Optional: OrcaFlex fairlead CSV and hydrostatic delta pressure."""

from __future__ import annotations

from pathlib import Path

import numpy as np
import pandas as pd

from read_openfast_out import OpenFASTOut
from read_wamit_pnl import WamitPanelGeometry


def read_orcaflex_fairlead_csv(
    path: str | Path,
    time_col: str = "Time",
    tension_col: str = "Tension",
) -> tuple[np.ndarray, np.ndarray]:
    df = pd.read_csv(path)
    return df[time_col].to_numpy(), df[tension_col].to_numpy()


def hydrostatic_delta_p(
    cfg: dict,
    of: OpenFASTOut,
    pnl: WamitPanelGeometry,
    panel_k: int,
) -> np.ndarray:
    ch = cfg["channels"]["motion"]
    heave = of.get(ch[2])
    roll = of.get(ch[3])
    pitch = of.get(ch[4])
    idx = int(np.where(pnl.K == panel_k)[0][0])
    return -cfg["rho"] * cfg["g"] * (heave + pnl.yct[idx] * roll - pnl.xct[idx] * pitch)
