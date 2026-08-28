"""Read OpenFAST 3.x tab-delimited ASCII .out files."""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

import numpy as np


@dataclass
class OpenFASTOut:
    time: np.ndarray
    data: np.ndarray
    channels: list[str]

    def get(self, name: str) -> np.ndarray:
        lower = [c.lower() for c in self.channels]
        try:
            idx = lower.index(name.lower())
        except ValueError as exc:
            raise KeyError(
                f"Channel '{name}' not found. Available: {', '.join(self.channels)}"
            ) from exc
        return self.data[:, idx]


def read_openfast_out(path: str | Path, required: list[str] | None = None) -> OpenFASTOut:
    path = Path(path)
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines()

    header_idx = None
    for i, line in enumerate(lines):
        if "Time" in line and "\t" in line:
            header_idx = i
            break
    if header_idx is None:
        raise ValueError(f"No tab-delimited header with 'Time' in {path}")

    headers = [h.strip() for h in lines[header_idx].split("\t")]
    numeric_rows = []
    for line in lines[header_idx + 1 :]:
        if not line.strip():
            continue
        parts = line.split("\t")
        try:
            numeric_rows.append([float(x) for x in parts[: len(headers)]])
        except ValueError:
            continue

    data = np.array(numeric_rows)
    time_col = next((i for i, h in enumerate(headers) if h.lower() == "time"), 0)
    of = OpenFASTOut(time=data[:, time_col], data=data, channels=headers)

    if required:
        lower = [h.lower() for h in headers]
        missing = [c for c in required if c.lower() not in lower]
        if missing:
            raise KeyError(f"Missing channels in .out: {missing}")

    return of
