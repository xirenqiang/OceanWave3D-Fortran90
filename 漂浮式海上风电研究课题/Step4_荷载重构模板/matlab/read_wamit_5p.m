function w5 = read_wamit_5p(filename, n_modes)
%READ_WAMIT_5P  Parse WAMIT frc.5p with INUMOPT5=1 (rad / diff separated).
%
%   w5 = read_wamit_5p('frc.5p')
%   w5 = read_wamit_5p('frc.5p', 6)
%
%   Output:
%     w5.period   [nPer x 1]     wave period [s]
%     w5.beta     [nBeta x 1]    heading [deg]
%     w5.rad      struct with fields:
%         K, M, H [nRec x 1 x n_modes] complex nondim pressure per mode
%     w5.diff     struct with fields:
%         K, M, beta, H [nRec x 1] complex nondim diffraction pressure
%
%   Radiation block line:  PER  M  K  Re1 Im1 Re2 Im2 ... Re6 Im6
%   Diffraction block:     PER  BETA  M  K  ReD ImD
%
%   See WAMIT manual §5.2 (INUMOPT5=1 format).

    if nargin < 2, n_modes = 6; end

    txt = fileread(filename);
    lines = splitlines(txt);

    w5 = struct();
    w5.period = [];
    w5.beta = [];

    rad.K = []; rad.M = []; rad.PER = []; rad.H = [];
    dif.K = []; dif.M = []; dif.PER = []; dif.BETA = []; dif.H = [];

    mode = 'unknown';  % 'rad' | 'diff'
    current_per = NaN;

    for i = 1:numel(lines)
        line = strtrim(lines{i});
        if isempty(line), continue; end
        vals = sscanf(line, '%f')';
        if isempty(vals), continue; end

        % Diffraction line: PER BETA M K Re Im  (6 values)
        if numel(vals) == 6 && mod(numel(vals)-4, 1) == 0
            per = vals(1); beta = vals(2); m = vals(3); k = vals(4);
            h = complex(vals(5), vals(6));
            dif.PER(end+1,1)  = per;
            dif.BETA(end+1,1) = beta;
            dif.M(end+1,1)    = m;
            dif.K(end+1,1)    = k;
            dif.H(end+1,1)    = h;
            if ~ismember(per, w5.period), w5.period(end+1,1) = per; end %#ok<AGROW>
            if ~ismember(beta, w5.beta), w5.beta(end+1,1) = beta; end %#ok<AGROW>
            mode = 'diff';
            continue;
        end

        % Radiation line: PER M K Re1 Im1 ... Re6 Im6  (3 + 2*n_modes)
        if numel(vals) == 3 + 2*n_modes
            per = vals(1); m = vals(2); k = vals(3);
            pairs = reshape(vals(4:end), 2, [])';
            h_modes = complex(pairs(:,1), pairs(:,2));
            rad.PER(end+1,1) = per;
            rad.M(end+1,1)   = m;
            rad.K(end+1,1)   = k;
            rad.H(end+1,:)   = h_modes.';
            if ~ismember(per, w5.period), w5.period(end+1,1) = per; end %#ok<AGROW>
            mode = 'rad';
            continue;
        end

        % Fallback: INUMOPT5=0 total pressure line: PER BETA M K Mod Pha Re Im
        if numel(vals) == 8
            warning('read_wamit_5p:TotalFormat', ...
                ['Line %d looks like INUMOPT5=0 (total pressure). ', ...
                 'Set INUMOPT5=1 in config.wam for Step-4 reconstruction.'], i);
        end
    end

    w5.period = sort(unique(w5.period));
    w5.beta   = sort(unique(w5.beta));
    w5.rad    = rad;
    w5.diff   = dif;
    w5.n_modes = n_modes;
end
