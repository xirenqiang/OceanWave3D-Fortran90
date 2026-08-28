function pnl = read_wamit_pnl(filename)
%READ_WAMIT_PNL  Read WAMIT gdf.pnl panel geometry file.
%
%   pnl = read_wamit_pnl('gdf.pnl')
%
%   Output struct fields:
%     K, M, xct, yct, zct, area, nx, ny, nz, rxn, ryn, rzn
%
%   Format (IPNLBPT=0, IPLOWHI=0): see WAMIT manual §5.2 / gdf.PNL table.

    fid = fopen(filename, 'r');
    if fid < 0
        error('read_wamit_pnl:FileNotFound', 'Cannot open %s', filename);
    end
    cleaner = onCleanup(@() fclose(fid));

    pnl = struct('K', [], 'M', [], 'xct', [], 'yct', [], 'zct', [], ...
                 'area', [], 'nx', [], 'ny', [], 'nz', [], ...
                 'rxn', [], 'ryn', [], 'rzn', []);

    while true
        line = strtrim(fgetl(fid));
        if ~ischar(line), break; end
        if isempty(line) || line(1) == '!', continue; end
        vals = sscanf(line, '%f');
        if numel(vals) < 10, continue; end

        % M K XCT YCT ZCT AREA nx ny nz rxn ryn rzn
        pnl.M(end+1,1)    = vals(1);
        pnl.K(end+1,1)    = vals(2);
        pnl.xct(end+1,1)  = vals(3);
        pnl.yct(end+1,1)  = vals(4);
        pnl.zct(end+1,1)  = vals(5);
        pnl.area(end+1,1) = vals(6);
        pnl.nx(end+1,1)   = vals(7);
        pnl.ny(end+1,1)   = vals(8);
        pnl.nz(end+1,1)   = vals(9);
        pnl.rxn(end+1,1)  = vals(10);
        pnl.ryn(end+1,1)  = vals(11);
        pnl.rzn(end+1,1)  = vals(12);
    end

    [~, ord] = sort(pnl.K);
    fn = fieldnames(pnl);
    for i = 1:numel(fn)
        pnl.(fn{i}) = pnl.(fn{i})(ord);
    end
end
