function cfg = config_example()
%CONFIG_EXAMPLE  Paths and constants for single-panel FFT reconstruction.
%
% Edit this file before running run_single_panel_demo.m

    cfg = struct();

    %% File paths (absolute or relative to matlab/ folder)
    cfg.wamit_5p   = '../../examples/wamit/frc.5p';   % WAMIT panel pressure (INUMOPT5=1)
    cfg.wamit_pnl  = '../../examples/wamit/gdf.pnl';  % panel geometry
    cfg.openfast_out = '../../examples/openfast/5MW_Land_DLL_WTurb.out';

    %% WAMIT dimensionalization (from your .gdf / config.wam)
    cfg.rho   = 1025;      % kg/m^3
    cfg.g     = 9.80665;   % m/s^2
    cfg.ulen  = 1.0;       % WAMIT ULEN [m] — MUST match gdf

    %% Target panel & heading
    cfg.panel_k   = 42;    % WAMIT panel index K (see gdf.pnl)
    cfg.wave_beta = 0;     % deg, must match OpenFAST sea state

    %% OpenFAST channel names (must exist as columns in .out)
    cfg.channels.time   = 'Time';
    cfg.channels.wave   = 'Wave1Elev';
    cfg.channels.motion = {'PtfmSurge','PtfmSway','PtfmHeave', ...
                           'PtfmRoll','PtfmPitch','PtfmYaw'};

    %% FFT / post-processing
    cfg.drop_start_s = 300;   % discard startup transient [s]
    cfg.drop_end_s   = 60;    % discard tail for FFT edge effects [s]
    cfg.hpf_cutoff_hz = 0.005; % optional high-pass on pressure [Hz], NaN to disable

    %% OrcaFlex 11.4 (not parsed here — apply in FEA step)
    cfg.orcaflex_note = ['Mooring tensions: export fairlead T(t) from OrcaFlex, ' ...
        'transform to body frame, apply at fairlead nodes in FEA.'];

end
