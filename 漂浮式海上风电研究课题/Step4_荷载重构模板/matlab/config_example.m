function cfg = config_example()
%CONFIG_EXAMPLE  Windows 本地路径 — 漂浮式海上风电研究课题
%
% 根目录: C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题

    cfg = struct();

    root = 'C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题';

    cfg.wamit_5p     = fullfile(root, '输入数据', 'wamit', 'frc.5p');
    cfg.wamit_pnl    = fullfile(root, '输入数据', 'wamit', 'gdf.pnl');
    cfg.openfast_out = fullfile(root, '输入数据', 'openfast', 'case.out');
    cfg.orcaflex_csv = fullfile(root, '输入数据', 'orcaflex', 'fairlead1.csv');
    cfg.output_dir   = fullfile(root, '输出结果');

    cfg.rho   = 1025;
    cfg.g     = 9.80665;
    cfg.ulen  = 1.0;       % 与 WAMIT .gdf 中 ULEN 一致

    cfg.panel_k   = 42;
    cfg.wave_beta = 0;     % deg，与 OpenFAST 海况浪向一致

    cfg.channels.time   = 'Time';
    cfg.channels.wave   = 'Wave1Elev';
    cfg.channels.motion = {'PtfmSurge','PtfmSway','PtfmHeave', ...
                           'PtfmRoll','PtfmPitch','PtfmYaw'};

    cfg.drop_start_s = 300;
    cfg.drop_end_s   = 60;
    cfg.hpf_cutoff_hz = 0.005;

end
