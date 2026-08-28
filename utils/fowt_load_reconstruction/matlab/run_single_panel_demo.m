%% RUN_SINGLE_PANEL_DEMO  WAMIT .5p + OpenFAST .out -> single panel p(t)
%
%  OpenFAST 3.5 + OrcaFlex 11.4:
%    Motion/wave from OpenFAST; mooring from OrcaFlex (not in this script).
%  OrcaFlex >= 11.5: direct panel export may replace this FFT path.

clear; clc; close all;

cfg = config_example();

assert(isfile(cfg.wamit_5p), 'Missing: %s', cfg.wamit_5p);
assert(isfile(cfg.wamit_pnl), 'Missing: %s', cfg.wamit_pnl);
assert(isfile(cfg.openfast_out), 'Missing: %s', cfg.openfast_out);

pnl = read_wamit_pnl(cfg.wamit_pnl);
w5  = read_wamit_5p(cfg.wamit_5p);

ch_list = [{cfg.channels.time}, cfg.channels.wave, cfg.channels.motion];
of = read_openfast_out(cfg.openfast_out, ch_list);

result = reconstruct_panel_pressure_fft(w5, of, cfg, cfg.panel_k);

idx = find(pnl.K == cfg.panel_k, 1);
if ~isempty(idx)
    fprintf('Panel K=%d  centroid (%.2f, %.2f, %.2f) m  area=%.3f m^2\n', ...
        cfg.panel_k, pnl.xct(idx), pnl.yct(idx), pnl.zct(idx), pnl.area(idx));
end

figure('Name', sprintf('Panel %d', cfg.panel_k));
plot(result.time, result.p_diff/1e3, 'DisplayName', 'Diffraction'); hold on;
plot(result.time, result.p_rad/1e3, 'DisplayName', 'Radiation');
plot(result.time, result.p_total/1e3, 'LineWidth', 1.2, 'DisplayName', 'Total');
hold off; xlabel('Time [s]'); ylabel('Pressure [kPa]');
title(sprintf('Panel K=%d, \\beta=%g^\\circ', cfg.panel_k, cfg.wave_beta));
legend('Location', 'best'); grid on;

fprintf('Peak |p| = %.2f kPa\n', max(abs(result.p_total))/1e3);
