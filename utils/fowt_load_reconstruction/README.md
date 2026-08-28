# FOWT Step-4 load reconstruction templates

Templates for **Step 4**: reconstruct distributed hydrodynamic pressure on one WAMIT panel
from **WAMIT `.5p`** transfer functions and **OpenFAST 3.5** time series (wave elevation +
platform 6-DOF motion).

## Your stack (OpenFAST 3.5 + OrcaFlex 11.4)

| Component | Role in Step 4 |
|-----------|----------------|
| **WAMIT** | Pre-compute `H_diff(ω)`, `H_rad,k(ω)` on body panels (`frc.5p`, `gdf.pnl`) |
| **OpenFAST 3.5 / HydroDyn** | Coupled motion `x_k(t)`, wave elevation `η(t)` — **drivers** for FFT reconstruction |
| **OrcaFlex 11.4** | Mooring tensions, fairlead kinematics — apply as **concentrated loads** in Step 5 (not in these scripts) |
| **OrcaFlex ≥ 11.5** | Can export panel pressures directly — **skip FFT reconstruction** if you upgrade |

### Recommended workflow (OrcaFlex 11.4)

```
WAMIT (panel TFs) ──► Step-4 scripts (this folder) ──► FEA pressure histories
OpenFAST 3.5 (motion, η, tower base) ──┘
OrcaFlex 11.4 (mooring T(t) at fairleads) ──────────► FEA concentrated loads (separate)
```

Keep **the same mass / CG / draft / mooring geometry** across WAMIT, OpenFAST, and OrcaFlex.

### WAMIT run settings (required)

In `config.wam` set:

```
INUMOPT5 = 1    ! separate radiation / diffraction panel pressures
```

In `frc` file enable Option 5. Use six rigid-body modes for one body.

Outputs used here:

- `frc.5p` — panel pressure transfer functions
- `gdf.pnl` — panel centroids, area, normals

### OpenFAST 3.5 outputs (required)

Add to the `.fst` `OutList` (HydroDyn + platform):

```
Wave1Elev
PtfmSurge, PtfmSway, PtfmHeave, PtfmRoll, PtfmPitch, PtfmYaw
PtfmTAe, PtfmTAg           ! translational accelerations (optional, for inertia loads)
TwrBsFxt, TwrBsFyt, TwrBsFzt, TwrBsMxt, TwrBsMyt, TwrBsMzt
```

Enable ASCII `.out` (`TabDelim = True`) or use `.outb` with [pyOpenFAST](https://github.com/OpenFAST/python-toolbox).

## Directory layout

```
matlab/
  config_example.m              % paths and physical constants
  read_wamit_5p.m               % parse INUMOPT5=1 frc.5p
  read_wamit_pnl.m              % parse gdf.pnl
  read_openfast_out.m           % parse OpenFAST 3.x ASCII .out
  reconstruct_panel_pressure_fft.m
  run_single_panel_demo.m       % end-to-end single-panel example

python/
  config_example.yaml
  read_wamit_5p.py
  read_wamit_pnl.py
  read_openfast_out.py
  reconstruct_panel_pressure_fft.py
  run_single_panel_demo.py
  requirements.txt
```

## Quick start

### MATLAB

```matlab
cd utils/fowt_load_reconstruction/matlab
edit config_example.m   % set file paths
run_single_panel_demo
```

### Python

```bash
cd utils/fowt_load_reconstruction/python
pip install -r requirements.txt
# edit config_example.yaml
python run_single_panel_demo.py --config config_example.yaml
```

## Physics note (WAMIT nondimensional pressure)

WAMIT Option-5 pressures are nondimensional (see WAMIT manual §3.5). Templates scale by:

```
p_dim [Pa] = p_nd * rho * g * ULEN
```

where `ULEN` is the WAMIT length scale from the `.gdf` file. **Verify** against one panel
pressure vs. `frc.out` for a single frequency before production runs.

## Verification checklist

1. Compare integrated `∑ p_i A_i` vs. OpenFAST/HydroDyn wave force for one frequency.
2. Check global equilibrium (tower + mooring + pressure ≈ Ma).
3. Drop first/last 5–10% of FFT time series (edge effects).
4. When upgrading to **OrcaFlex 11.5+**, compare one DLC against direct panel export.

## References

- WAMIT manual Ch. 5 — `.5p` / `.pnl` formats
- JOET 40(1) 2026 — FFT load reconstruction for semi-sub FOWT
- OpenFAST 3.5 documentation — OutList and HydroDyn
