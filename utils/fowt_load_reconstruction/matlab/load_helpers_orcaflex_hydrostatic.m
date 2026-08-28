function moor = read_orcaflex_fairlead_csv(filename, time_col, tension_col)
%READ_ORCAFLEX_FAIRLEAD_CSV  Import mooring tension from OrcaFlex CSV export.
%
%   OrcaFlex 11.4: export fairlead Effective Tension via Results -> CSV.
%   Apply in body-fixed frame at fairlead nodes in FEA.

    tbl = readtable(filename);
    moor.time = tbl.(time_col);
    moor.tension = tbl.(tension_col);
end

function dP = hydrostatic_delta_p(cfg, of, pnl, panel_k)
%HYDROSTATIC_DELTA_P  Time-varying hydrostatic increment (JOET Eq. 7).

    rho = cfg.rho;
    g   = cfg.g;
    heave = of.get(cfg.channels.motion{3});
    roll  = of.get(cfg.channels.motion{4});
    pitch = of.get(cfg.channels.motion{5});
    idx = find(pnl.K == panel_k, 1);
    x = pnl.xct(idx);
    y = pnl.yct(idx);
    dP = -rho * g * (heave + y .* roll - x .* pitch);
end
