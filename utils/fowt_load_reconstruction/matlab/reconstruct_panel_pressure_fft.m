function result = reconstruct_panel_pressure_fft(w5, of, cfg, panel_k)
%RECONSTRUCT_PANEL_PRESSURE_FFT  Single-panel pressure via FFT (linear theory).
%
%   result = reconstruct_panel_pressure_fft(w5, of, cfg, panel_k)
%
%   Method (per JOET 2026):
%     p_diff(t) = IFFT[ H_diff(omega) * FFT(eta(t)) ]
%     p_rad(t)  = sum_k IFFT[ H_rad,k(omega) * FFT(x_k(t)) ]

    dt = median(diff(of.time));
    fs = 1 / dt;

    t0 = cfg.drop_start_s;
    t1 = of.time(end) - cfg.drop_end_s;
    mask = of.time >= t0 & of.time <= t1;
    t = of.time(mask);

    eta = of.get(cfg.channels.wave);
    eta = eta(mask);

    motion = zeros(numel(t), 6);
    for k = 1:6
        q = of.get(cfg.channels.motion{k});
        motion(:, k) = q(mask);
    end

    Nfft = 2^nextpow2(numel(t));
    freq = (0:Nfft-1)' * (fs / Nfft);
    omega = 2 * pi * freq;

    H_diff = interp_wamit_diff(w5, panel_k, cfg.wave_beta, omega);
    H_rad  = interp_wamit_rad(w5, panel_k, omega);

    eta_f = fft(eta, Nfft);
    p_diff_nd = real(ifft(H_diff .* eta_f, Nfft));
    p_diff_nd = p_diff_nd(1:numel(t));

    p_rad_nd = zeros(numel(t), 1);
    for k = 1:6
        xk_f = fft(motion(:, k), Nfft);
        p_rad_nd = p_rad_nd + real(ifft(H_rad(:, k) .* xk_f, Nfft));
    end
    p_rad_nd = p_rad_nd(1:numel(t));

    scale = cfg.rho * cfg.g * cfg.ulen;
    p_diff = scale * p_diff_nd;
    p_rad  = scale * p_rad_nd;
    p_total = p_diff + p_rad;

    if isfield(cfg, 'hpf_cutoff_hz') && ~isnan(cfg.hpf_cutoff_hz)
        p_total = highpass_simple(p_total, dt, cfg.hpf_cutoff_hz);
    end

    result = struct();
    result.time = t;
    result.panel_k = panel_k;
    result.p_diff = p_diff;
    result.p_rad = p_rad;
    result.p_total = p_total;
    result.dt = dt;
    result.Nfft = Nfft;
end

function H = interp_wamit_diff(w5, panel_k, beta_target, omega)
    dif = w5.diff;
    idx = dif.K == panel_k & abs(dif.BETA - beta_target) < 1e-3;
    if ~any(idx)
        error('No diffraction data for panel K=%d, beta=%g', panel_k, beta_target);
    end
    per_unique = unique(dif.PER(idx));
    H_wamit = zeros(numel(per_unique), 1);
    for i = 1:numel(per_unique)
        j = idx & abs(dif.PER - per_unique(i)) < 1e-6;
        H_wamit(i) = mean(dif.H(j));
    end
    om_wamit = 2 * pi ./ per_unique;
    H = interp1(om_wamit, H_wamit, omega, 'linear', 0);
end

function H = interp_wamit_rad(w5, panel_k, omega)
    rad = w5.rad;
    idx = rad.K == panel_k;
    if ~any(idx)
        error('No radiation data for panel K=%d', panel_k);
    end
    per_unique = unique(rad.PER(idx));
    n_modes = w5.n_modes;
    H_wamit = zeros(numel(per_unique), n_modes);
    for i = 1:numel(per_unique)
        j = idx & abs(rad.PER - per_unique(i)) < 1e-6;
        H_wamit(i, :) = mean(rad.H(j, :), 1);
    end
    om_wamit = 2 * pi ./ per_unique;
    H = zeros(numel(omega), n_modes);
    for k = 1:n_modes
        H(:, k) = interp1(om_wamit, H_wamit(:, k), omega, 'linear', 0);
    end
end

function y = highpass_simple(x, dt, fc)
    alpha = exp(-2 * pi * fc * dt);
    y = zeros(size(x));
    for i = 2:numel(x)
        y(i) = alpha * (y(i-1) + x(i) - x(i-1));
    end
end
