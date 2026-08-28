"""FFT-based single-panel pressure reconstruction."""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any

import numpy as np

from read_wamit_5p import Wamit5p
from read_openfast_out import OpenFASTOut


@dataclass
class PanelPressureResult:
    time: np.ndarray
    panel_k: int
    p_diff: np.ndarray
    p_rad: np.ndarray
    p_total: np.ndarray
    dt: float
    nfft: int


def _interp_diff(w5: Wamit5p, panel_k: int, beta: float, omega: np.ndarray) -> np.ndarray:
    mask = (w5.diff_k == panel_k) & (np.abs(w5.diff_beta - beta) < 1e-3)
    if not np.any(mask):
        raise ValueError(f"No diffraction data for panel K={panel_k}, beta={beta}")
    pers = np.unique(w5.diff_per[mask])
    h_vals = np.array([np.mean(w5.diff_h[mask & (w5.diff_per == p)]) for p in pers])
    om_wamit = 2 * np.pi / pers
    re = np.interp(omega, om_wamit, h_vals.real, left=0.0, right=0.0)
    im = np.interp(omega, om_wamit, h_vals.imag, left=0.0, right=0.0)
    return re + 1j * im


def _interp_rad(w5: Wamit5p, panel_k: int, omega: np.ndarray) -> np.ndarray:
    mask = w5.rad_k == panel_k
    if not np.any(mask):
        raise ValueError(f"No radiation data for panel K={panel_k}")
    pers = np.unique(w5.rad_per[mask])
    h_wamit = np.zeros((len(pers), w5.n_modes), dtype=complex)
    for i, p in enumerate(pers):
        h_wamit[i, :] = np.mean(w5.rad_h[mask & (w5.rad_per == p)], axis=0)
    om_wamit = 2 * np.pi / pers
    h_out = np.zeros((len(omega), w5.n_modes), dtype=complex)
    for k in range(w5.n_modes):
        re = np.interp(omega, om_wamit, h_wamit[:, k].real, left=0, right=0)
        im = np.interp(omega, om_wamit, h_wamit[:, k].imag, left=0, right=0)
        h_out[:, k] = re + 1j * im
    return h_out


def reconstruct_panel_pressure_fft(
    w5: Wamit5p,
    of: OpenFASTOut,
    cfg: dict[str, Any],
    panel_k: int,
) -> PanelPressureResult:
    dt = float(np.median(np.diff(of.time)))
    fs = 1.0 / dt

    t0 = cfg["drop_start_s"]
    t1 = of.time[-1] - cfg["drop_end_s"]
    mask = (of.time >= t0) & (of.time <= t1)
    t = of.time[mask]

    eta = of.get(cfg["channels"]["wave"])[mask]
    motion = np.column_stack([of.get(ch)[mask] for ch in cfg["channels"]["motion"]])

    nfft = int(2 ** np.ceil(np.log2(len(t))))
    freq = np.arange(nfft) * (fs / nfft)
    omega = 2 * np.pi * freq

    h_diff = _interp_diff(w5, panel_k, cfg["wave_beta"], omega)
    h_rad = _interp_rad(w5, panel_k, omega)

    eta_f = np.fft.rfft(eta, n=nfft)
    omega_r = 2 * np.pi * np.fft.rfftfreq(nfft, d=dt)
    h_diff_r = np.interp(omega_r, omega, h_diff.real, left=0, right=0) + 1j * np.interp(
        omega_r, omega, h_diff.imag, left=0, right=0
    )
    p_diff_nd = np.fft.irfft(h_diff_r * eta_f, n=nfft)[: len(t)]

    p_rad_nd = np.zeros(len(t))
    for mode in range(w5.n_modes):
        xk_f = np.fft.rfft(motion[:, mode], n=nfft)
        h_rad_r = np.interp(omega_r, omega, h_rad[:, mode].real, left=0, right=0) + 1j * np.interp(
            omega_r, omega, h_rad[:, mode].imag, left=0, right=0
        )
        p_rad_nd += np.fft.irfft(h_rad_r * xk_f, n=nfft)[: len(t)]

    scale = cfg["rho"] * cfg["g"] * cfg["ulen"]
    p_diff = scale * p_diff_nd
    p_rad = scale * p_rad_nd
    p_total = p_diff + p_rad

    hpf = cfg.get("hpf_cutoff_hz")
    if hpf is not None:
        alpha = np.exp(-2 * np.pi * float(hpf) * dt)
        y = np.zeros_like(p_total)
        for i in range(1, len(p_total)):
            y[i] = alpha * (y[i - 1] + p_total[i] - p_total[i - 1])
        p_total = y

    return PanelPressureResult(
        time=t,
        panel_k=panel_k,
        p_diff=p_diff,
        p_rad=p_rad,
        p_total=p_total,
        dt=dt,
        nfft=nfft,
    )
