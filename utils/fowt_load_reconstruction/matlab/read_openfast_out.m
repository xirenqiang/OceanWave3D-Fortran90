function of = read_openfast_out(filename, channel_names)
%READ_OPENFAST_OUT  Read OpenFAST 3.x tab-delimited ASCII .out file.
%
%   of = read_openfast_out('case.out')
%   of = read_openfast_out('case.out', {'Time','Wave1Elev','PtfmSurge'})
%
%   Output struct:
%     of.time          [Nt x 1]
%     of.data          [Nt x Nch] numeric matrix
%     of.channels      {1 x Nch} channel names
%     of.get(name)     returns column vector for channel name

    if nargin < 2, channel_names = {}; end

    fid = fopen(filename, 'r');
    if fid < 0
        error('read_openfast_out:FileNotFound', 'Cannot open %s', filename);
    end
    cleaner = onCleanup(@() fclose(fid));

    header_line = '';
    while true
        line = fgetl(fid);
        if ~ischar(line), error('No header found in %s', filename); end
        if contains(line, 'Time') && contains(line, char(9))
            header_line = line;
            break;
        end
    end

    headers = strsplit(strtrim(header_line), sprintf('\t'));
    headers = strtrim(headers);

    fmt = repmat('%f', 1, numel(headers));
    raw = textscan(fid, fmt, 'Delimiter', '\t', 'MultipleDelimsAsOne', false);

    of.data = cell2mat(raw);
    of.channels = headers;
    idx_time = find(strcmpi(headers, 'Time'), 1);
    if isempty(idx_time), idx_time = 1; end
    of.time = of.data(:, idx_time);

    of.get = @(name) local_get_column(of, name);

    if ~isempty(channel_names)
        missing = setdiff(channel_names, headers, 'stable');
        if ~isempty(missing)
            error('read_openfast_out:MissingChannel', ...
                'Channels not in .out: %s', strjoin(missing, ', '));
        end
    end
end

function col = local_get_column(of, name)
    idx = find(strcmpi(of.channels, name), 1);
    if isempty(idx)
        error('Channel "%s" not found. Available: %s', name, strjoin(of.channels, ', '));
    end
    col = of.data(:, idx);
end
