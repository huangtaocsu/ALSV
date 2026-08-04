clc; clear; close all;

% ---------- multiview  ----------%
multi_dir   = 'palace100_raw_matches.txt';           % 多视图结果目录
multi_output = 'ALSV.txt' ; % 多视图输入

% ---------- multiview ALSV procesing  ----------%
runtime = ALPMM_filter(multi_dir, multi_output, 0.5, 0.5);

%---------Results visualization----------%

ALPM_filter_debug2( ...
    'ALSV.txt', ...
    'images', 'jpg', 0.5, 0.5);







