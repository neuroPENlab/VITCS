function summary = run_paired_bootstrap_encoding(basedir, CSp_paths, CSm_paths, output_dir, varargin)
%   Subject-wise (paired) bootstrap of VITCS-family weights + Haufe encoding map.
%
%   summary = RUN_PAIRED_BOOTSTRAP_ENCODING(basedir, CSp_paths, CSm_paths, output_dir)
%   summary = RUN_PAIRED_BOOTSTRAP_ENCODING(..., 'n_boot', 5000, 'C', 1, ...
%                 'seed', 20261016, 'use_parallel', true, 'model_label', 'VITCS')
%
%   PAIRED BOOTSTRAP
%   run_bootstrap_feature_stability.m used predict(..., 'bootweights'),
%   which calls MATLAB bootstrp() on the rows of obj.dat' - i.e. it
%   resamples the 2*n IMAGES independently (CanlabCore predict.m,
%   subfunction boot_weights). A participant's CS+ image can be drawn
%   without their CS- image, and the CS+/CS- balance varies across
%   samples. Here we resample the n PARTICIPANTS with replacement and
%   always keep each participant's CS+/CS- pair together, matching the
%   paired (within-subject) forced-choice design.
%
%   ENCODING (FORWARD-MODEL) PATTERN, Haufe et al. 2014,
%   NeuroImage 87:96-110, Eq. 6. For a linear decoder with weights w and
%   decision values yhat = X*w:
%         A = Cov(X, yhat) / Var(yhat)          (= Cov(X)*w / Var(yhat))
%   A shows which voxels' signal covaries with the decoded CS+ vs CS-
%   signal and can be read like an activation map. w can additionally
%   contain "suppressor" voxels that carry no CS+/CS- information but
%   help cancel shared noise. We also save structure coefficients
%   r = Corr(X, yhat), a correlation-scaled version of A.
%   A and r are recomputed inside every bootstrap sample, so the same
%   paired bootstrap gives voxel-wise inference for w, A and r.
%
%   Inference convention (same as CANlab predict 'bootweights', so the
%   new and original maps are comparable): Z = bootstrap mean / bootstrap
%   SD, two-tailed p from the normal distribution, Benjamini-Hochberg FDR
%   over in-mask voxels. A sign-proportion p is also returned.
%
%   OUTPUTS (written to output_dir, prefixed with model_label)
%     *_pairedboot_weights_{unthr,fdr05,unc001,unc01}.nii
%     *_encoding_haufe_{unthr,fdr05,unc001,unc01}.nii
%     *_structure_coef_{unthr,fdr05}.nii
%     *_weight_vs_encoding_labels_fdr05.nii   (codes below)
%         1 = w and A significant, same sign    (informative + encoding)
%         2 = w significant, A not significant  (candidate suppressor)
%         3 = w and A significant, opposite sign (suppressor-like)
%         4 = A significant, w not significant  (encodes, not weighted)
%     *_paired_bootstrap_encoding_summary.mat / .txt
%
%   Dependencies: CANlab Core Tools (fmri_data, predict, statistic_image,
%   threshold, write, replace_empty), Spider toolbox (cv_svm),
%   Statistics and Machine Learning Toolbox, (optional) Parallel Toolbox.

p = inputParser;
addParameter(p, 'n_boot', 5000, @isnumeric);
addParameter(p, 'C', 1, @isnumeric);
addParameter(p, 'seed', 20261016, @isnumeric);
addParameter(p, 'use_parallel', true, @islogical);
addParameter(p, 'model_label', 'VITCS', @ischar);
parse(p, varargin{:});
opt = p.Results;

if ~exist(output_dir, 'dir'); mkdir(output_dir); end

%% Paths and training data (identical to run_bootstrap_feature_stability.m)
datadir = fullfile(basedir, 'data');
maskdir = fullfile(datadir, 'brainmask.nii');

tr_set = load(fullfile(datadir, 'training_data.mat')).tr_set;
n_sub  = sum(tr_set);

training_data = fmri_data([CSp_paths(tr_set), CSm_paths(tr_set)], maskdir);
training_data.Y = [ones(n_sub, 1); -ones(n_sub, 1)];
training_data = replace_empty(training_data);   % every map lives in the full in-mask space

% Rows 1:n_sub are CS+, rows n_sub+1:2*n_sub are CS- of the SAME participants,
% in the same order (that is how the paths are concatenated above).
X     = training_data.dat';                     % [2*n_sub x n_vox], kept single to save RAM
Y     = training_data.Y;
n_vox = size(X, 2);

%% Full-sample model: weights, encoding pattern, univariate reference
fprintf('Fitting full-sample model (C = %g)...\n', opt.C);
w_full = fit_svm_weights(training_data, opt.C, n_vox);
[A_full, r_full] = haufe_pattern(X, w_full);

% Univariate paired t-map (CS+ - CS-), for comparison with A
d      = double(X(1:n_sub, :)) - double(X(n_sub+1:end, :));
t_univ = (mean(d, 1) ./ (std(d, 0, 1) ./ sqrt(n_sub)))';
t_univ(~isfinite(t_univ)) = 0;
clear d

%% Paired bootstrap
% Draw all resamples up front so results are reproducible with or
% without a parallel pool (the original analysis used rng 'shuffle').
rng(opt.seed, 'twister');
boot_subj = randi(n_sub, n_sub, opt.n_boot);

sum_w = zeros(n_vox, 1); ss_w = sum_w; pos_w = sum_w;
sum_A = zeros(n_vox, 1); ss_A = sum_A; pos_A = sum_A;
sum_r = zeros(n_vox, 1); ss_r = sum_r;

template = training_data;
C        = opt.C;
n_boot   = opt.n_boot;
if opt.use_parallel, max_workers = Inf; else, max_workers = 0; end

fprintf('Paired bootstrap: %d samples of %d participants...\n', n_boot, n_sub);
t0 = tic;
parfor (b = 1:n_boot, max_workers)
    s    = boot_subj(:, b);
    rows = [s; s + n_sub];          % participant's CS+ and CS- always drawn together

    obj_b     = template;
    obj_b.dat = template.dat(:, rows);
    obj_b.Y   = Y(rows);

    w_b        = fit_svm_weights(obj_b, C, n_vox);
    [A_b, r_b] = haufe_pattern(X(rows, :), w_b);

    % running sums only: storing 5000 x n_vox maps would need tens of GB
    sum_w = sum_w + w_b;  ss_w = ss_w + w_b.^2;  pos_w = pos_w + (w_b > 0);
    sum_A = sum_A + A_b;  ss_A = ss_A + A_b.^2;  pos_A = pos_A + (A_b > 0);
    sum_r = sum_r + r_b;  ss_r = ss_r + r_b.^2;
end
fprintf('Done in %.0f min\n', toc(t0) / 60);

[w_Z, w_p, w_ste, w_pprop] = boot_stats(sum_w, ss_w, pos_w, n_boot);
[A_Z, A_p, A_ste, A_pprop] = boot_stats(sum_A, ss_A, pos_A, n_boot);
[r_Z, r_p, r_ste]          = boot_stats(sum_r, ss_r, [], n_boot);

sig_w = fdr_bh(w_p, 0.05);
sig_A = fdr_bh(A_p, 0.05);
sig_r = fdr_bh(r_p, 0.05);

%% Write maps
lab = opt.model_label;
write_set(w_full, w_p, w_ste, sig_w, training_data, maskdir, output_dir, [lab '_pairedboot_weights'], true);
write_set(A_full, A_p, A_ste, sig_A, training_data, maskdir, output_dir, [lab '_encoding_haufe'], true);
write_set(r_full, r_p, r_ste, sig_r, training_data, maskdir, output_dir, [lab '_structure_coef'], false);

labels = zeros(n_vox, 1);
labels(sig_w &  sig_A & sign(w_full) == sign(A_full)) = 1;
labels(sig_w & ~sig_A)                                = 2;
labels(sig_w &  sig_A & sign(w_full) ~= sign(A_full)) = 3;
labels(~sig_w & sig_A)                                = 4;
lab_img = statistic_image('dat', labels, 'volInfo', training_data.volInfo, ...
    'removed_voxels', training_data.removed_voxels);
lab_img.fullpath = fullfile(output_dir, [lab '_weight_vs_encoding_labels_fdr05.nii']);
write(lab_img);

%% Summary
summary = struct();
summary.n_sub = n_sub; summary.n_vox = n_vox; summary.n_boot = n_boot; summary.seed = opt.seed;
summary.corr_w_A      = corr(w_full, A_full);
summary.corr_w_tuniv  = corr(w_full, t_univ);
summary.corr_A_tuniv  = corr(A_full, t_univ);
summary.corr_r_tuniv  = corr(r_full, t_univ);
summary.corr_w_bootmean = corr(w_full, sum_w / n_boot);   % same check CANlab prints
summary.n_sig_w = sum(sig_w); summary.n_sig_A = sum(sig_A); summary.n_sig_r = sum(sig_r);
summary.n_label = arrayfun(@(k) sum(labels == k), 1:4);
summary.pct_sigw_also_encoding = 100 * summary.n_label(1) / max(summary.n_sig_w, 1);
summary.agree_Z_vs_sign_proportion_w = mean(fdr_bh(w_pprop, .05) == sig_w);

save(fullfile(output_dir, [lab '_paired_bootstrap_encoding_summary.mat']), 'summary', ...
    'w_full', 'A_full', 'r_full', 't_univ', 'w_Z', 'A_Z', 'r_Z', 'w_p', 'A_p', 'r_p', ...
    'w_pprop', 'A_pprop', 'labels', 'boot_subj');

fid = fopen(fullfile(output_dir, [lab '_paired_bootstrap_encoding_summary.txt']), 'w');
fn = fieldnames(summary);
for i = 1:numel(fn)
    fprintf(fid, '%s: %s\n', fn{i}, mat2str(summary.(fn{i}), 4));
    fprintf('%s: %s\n', fn{i}, mat2str(summary.(fn{i}), 4));
end
fclose(fid);

end

% =====================================================================
function w = fit_svm_weights(obj, C, n_vox)
% Same call as the original analysis (cv_svm, nfolds = 1 -> fit on all rows).
[~, st] = predict(obj, 'algorithm_name', 'cv_svm', 'nfolds', 1, 'C', C, ...
    'error_type', 'mcr', 'verbose', 0);
w_obj = replace_empty(st.weight_obj);
w = double(w_obj.dat(:));
assert(numel(w) == n_vox, ...
    'Weights (%d voxels) and data (%d voxels) are in different spaces', numel(w), n_vox);
end

function [A, r] = haufe_pattern(X, w)
% Haufe et al. (2014), Eq. 6, without forming the n_vox x n_vox covariance.
X   = double(X);
n   = size(X, 1);
Xc  = X - mean(X, 1);
yh  = Xc * w;                       % the intercept does not affect covariances
yh  = yh - mean(yh);
cov_xy = (Xc' * yh) / (n - 1);      % Cov(x_v, yhat) for every voxel v
var_y  = (yh' * yh) / (n - 1);
A = cov_xy / var_y;
sd_x = sqrt(sum(Xc .^ 2, 1)' / (n - 1));
r = cov_xy ./ (sd_x * sqrt(var_y));
r(sd_x == 0) = 0;
end

function [Z, p, ste, pprop] = boot_stats(s, ss, pos, B)
mu  = s / B;
ste = sqrt(max(ss / B - mu .^ 2, 0) * B / (B - 1));
ste(ste == 0) = Inf;                % constant voxels -> Z = 0, p = 1 (as in CANlab)
Z   = mu ./ ste;
p   = 2 * (1 - normcdf(abs(Z)));
pprop = [];
if ~isempty(pos)
    pprop = max(2 * min(pos, B - pos) / B, 1 / B);
end
end

function sig = fdr_bh(p, q)
% Benjamini-Hochberg over voxels with a defined p-value.
p = p(:); sig = false(size(p));
ok = find(isfinite(p));
[ps, idx] = sort(p(ok));
m = numel(ps);
k = find(ps <= (1:m)' / m * q, 1, 'last');
if ~isempty(k), sig(ok(idx(1:k))) = true; end
end

function write_set(dat, p, ste, sig_fdr, ref, maskdir, outdir, prefix, write_unc)
si = statistic_image('dat', dat, 'volInfo', ref.volInfo, 'p', p, 'ste', ste, ...
    'removed_voxels', ref.removed_voxels);

si.fullpath = fullfile(outdir, [prefix '_unthr.nii']);
write(si);

si_fdr = si; si_fdr.dat(~sig_fdr) = 0;
si_fdr.fullpath = fullfile(outdir, [prefix '_fdr05.nii']);
write(si_fdr);

if write_unc   % same visualization thresholds as run_bootstrap_feature_stability.m
    u001 = threshold(si, .001, 'unc', 'mask', maskdir);
    u001.fullpath = fullfile(outdir, [prefix '_unc001.nii']); write(u001, 'thresh');
    u01  = threshold(si, .01,  'unc', 'mask', maskdir);
    u01.fullpath  = fullfile(outdir, [prefix '_unc01.nii']);  write(u01, 'thresh');
end
end
