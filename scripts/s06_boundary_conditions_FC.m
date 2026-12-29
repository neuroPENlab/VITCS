%% s06_boundary_conditions_FC.m
% -------------------------------------------------------------------
% Boundary conditions of the signatures: forced-choice classification in
% independent datasets (Studies 3, 4, 9, 11, 12 and 13: threat
% conditioning, emotional arousal and reward tasks). Saves accuracy, AUC
% and effect sizes, paired comparisons between signatures (uncorrected
% McNemar p) and ROC plots.
%
% Requires s02_train_VITCS_signature.m to have been run first.
% Dependencies: CANlab Core Tools, SPM12, Neuroimaging_Pattern_Masks,
%               Statistics and Machine Learning Toolbox,
%               utils/bootstrap_auc_ci.m
% -------------------------------------------------------------------
clear; clc;
addpath('utils');

%% User-defined paths (TO EDIT)
basedir = '<PATH_TO_PROJECT>';   % <-- EDIT THIS, same as s01_train_test_split.m
datadir = fullfile(basedir, 'data');   % <-- if necessary, EDIT THIS
% Path to study data
path_studies = '<PATH_TO_SUITAS_STUDY_DATA>';    % <-- EDIT THIS
path_reddan = '<PATH_TO_REDDAN_STUDY_DATA>';    % <-- EDIT THIS
hcp_scores_path = '<PATH_TO_HCP-YA_DATA>';
list_subj_mid = {'<list_of_subjects_MID_STUDY13>'};
contrastdir_mid1 = '<PATH_TO_MID_STUDY13_1>';
contrastdir_mid2 = '<PATH_TO_MID_STUDY13_2>';

maskdir = fullfile(datadir, 'brainmask.nii');
metric = 'dot_product';

savedir = fullfile(basedir, 'results', 'Boundary_conditions');
out_file = fullfile(savedir, 'specificity_classification_results.xlsx');

%% Which analysis run
n_sigs = 3; % Change this number depending on which signatures you want to include
rng(1); 

% --- Load signatures
switch n_sigs
    case 1      % Only VITCS
        vitcs = fmri_data(fullfile(basedir, 'results', 'VITCS_development', ...
            'VITCS_unthresholded_10foldCV.nii'), maskdir);
        sigs_names = {'VITCS'};
        sigs = {vitcs};
    case 2      % VITCS and Reddan-Threat
        vitcs = fmri_data(fullfile(basedir, 'results', 'VITCS_development', ...
            'VITCS_unthresholded_10foldCV.nii'), maskdir);
        reddan_threat = load_image_set('csplus');
        sigs_names = {'VITCS', 'Reddan-Threat'};
        sigs = {vitcs, reddan_threat};
    case 3      % VITCS, Reddan-Threat and Liu-SUITAS
        vitcs = fmri_data(fullfile(basedir, 'results', 'VITCS_development', ...
            'VITCS_unthresholded_10foldCV.nii'), maskdir);
        reddan_threat = load_image_set('csplus');
        liu_suitas = fmri_data(fullfile(path_studies, 'unthresholded_pattern_weights.nii'), maskdir);
        sigs_names = {'VITCS', 'Reddan-Threat', 'Liu-SUITAS'};
        sigs = {vitcs, reddan_threat, liu_suitas};
end
if ~exist(savedir, 'dir'); mkdir(savedir); end

%%
results = struct();

% --- Study 4 from suitas (Study 3)
S4 = load(fullfile(path_studies, 'Study4_threatconditioning_joe.mat'));
results.S3 = run_forced_choice(S4.threat, sigs, sigs_names, metric, 'Study 3: Visual Threat-conditioning task\nCS+ vs CS-', savedir);

% --- Reddan study (Study 4)
files_csp = filenames(fullfile(path_reddan, '**/con_0001.img'), 'char', 'absolute');
files_csm = filenames(fullfile(path_reddan, '**/con_0002.img'), 'char', 'absolute');
reddan_cs = fmri_data([files_csp; files_csm]);
reddan_cs.Y = [ones(length(files_csp), 1); zeros(length(files_csm), 1)];

results.S4 = run_forced_choice(reddan_cs, sigs, sigs_names, metric, 'Study 4: Auditory Threat-conditioning task\nCS+ vs CS-', savedir);

% --- Study 8 from suitas  (Study 9)
S8 = load(fullfile(path_studies, 'Study8_Arousing_pics.mat'));
results.S9 = run_forced_choice(S8.Arousal, sigs, sigs_names, metric, 'Study 9: Emotional arousal pictures task\nHigh-arousing negative vs Low-arousing neutral', savedir);

% --- Study 7 from suitas  (Study 11)
S7_1 = load(fullfile(path_studies, 'Study7_Loss_neutral_n100.mat'));
results.S11_1 = run_forced_choice(S7_1.Loss_neutral, sigs, sigs_names, metric, 'Study 11.1: MID task\nLoss vs neutral', savedir);

S7_2 = load(fullfile(path_studies, 'Study7_Reward_neutral_n100.mat'));
results.S11_2 = run_forced_choice(S7_2.Reward_neutral, sigs, sigs_names, metric, 'Study 11.2: MID task\nReward vs neutral', savedir);

% --- Human Connectome Project Young Adult (HCP-YA) - N = 1,061  (Study 12)
VITCS_scores = load(hcp_scores_path).VITCS_scores;

if strcmp(metric, 'dot_product')
    scores = VITCS_scores.condition_scores{2};          % [:,1]=reward, [:,2]=punish; dot product
else
    scores = VITCS_scores.condition_scores_cosine{2}; % same, cosine similarity
end

create_figure('Classification Study 12');
rp = roc_plot([scores(:, 1); scores(:, 2)], [ones(size(scores, 1), 1); zeros(size(scores, 1), 1)], ...
    'twochoice', 'color', [.7 .3 .3]);
rp.line_handle(2).LineWidth = 3;
% Anotación sobre el plot combinado (ejecutar después de dibujar las 3 signaturas)
if rp.accuracy_p < 0.001, ptxt = 'p < 0.001';
else, ptxt = sprintf('p = %.2f', round(rp.accuracy_p,2)); end
txt = sprintf('%s: acc = %.0f%%, %s', 'VITCS', round(rp.accuracy*100), ptxt);
text(0.97, 0.18, txt, 'Units', 'normalized', 'Color', [.7 .3 .3], 'FontSize', 14, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'right', 'VerticalAlignment', 'bottom', 'Interpreter', 'none');
title(sprintf('Study 12: Gambling task\nReward vs punishment'), 'Interpreter', 'none');
set(gca, 'FontSize', 22, 'linewidth', 2);
set(gcf, 'Color', 'w');
exportgraphics(gcf, fullfile(savedir, 'Study_12_forced_choice.png'), 'Resolution', 300);

auc_ci = bootstrap_auc_ci(scores(:, 1), scores(:, 2), 5000, 1);
dif_hcp = scores(:, 1) - scores(:, 2);
d = mean(dif_hcp) / std(dif_hcp); % Cohen's D

res = array2table(nan(1, 9), 'VariableNames', {'N_pairs','accuracy','sensitivity', 'specificity', ...
    'AUC','AUC_ci_low','AUC_ci_high','p_value','cohens_d_z'}, 'RowNames', {'VITCS'});
res{1,:} = [numel(scores(:, 1)), rp.accuracy, rp.sensitivity, rp.specificity, ...
    rp.AUC, auc_ci, rp.accuracy_p, d];
results.HCP_YA  = struct('res', res, 'names', {{'VITCS'}});

% --- Monetary Incentive Delay (MID) task - N = 39  (Study 13)
contrast_subpath_mid = 'stats_mid_2026'; % <-- EDIT THIS, if necessary

cuegain_file = 'con_0005';
cueloss_file = 'con_0006';
gain_file = 'con_0003';
fixation_file = 'con_0007';

cuegain_paths = fullfile(contrastdir_mid1, list_subj_mid, contrast_subpath_mid, [cuegain_file '.nii']);
cueloss_paths = fullfile(contrastdir_mid1, list_subj_mid, contrast_subpath_mid, [cueloss_file '.nii']);
gain_paths = fullfile(contrastdir_mid2, list_subj_mid, contrast_subpath_mid, [gain_file '.nii']);
fixation_paths = fullfile(contrastdir_mid2, list_subj_mid, contrast_subpath_mid, [fixation_file '.nii']);

mid_cuegain_cueloss = fmri_data([cuegain_paths, cueloss_paths]);
mid_cuegain_cueloss.Y = [ones(length(cuegain_paths), 1); zeros(length(cueloss_paths), 1)];
results.S13_1 = run_forced_choice(mid_cuegain_cueloss, sigs, sigs_names, metric, 'Study 13.1: MID task\nCue Gain vs Cue Loss', savedir);

mid_gain_fix = fmri_data([gain_paths, fixation_paths]);
mid_gain_fix.Y = [ones(length(gain_paths), 1); zeros(length(fixation_paths), 1)];
results.S13_2 = run_forced_choice(mid_gain_fix, sigs, sigs_names, metric, 'Study 13.2: MID task\nGain vs Fixation', savedir);

%% Exportar a Excel
if exist(out_file, 'file'), delete(out_file); end
studies = fieldnames(results);
T_sig = table(); T_pair = table();

for k = 1:numel(studies)
    R  = results.(studies{k});
    ns = height(R.res);
    r  = R.res;  r.Properties.RowNames = {};
    % [~, aci] = binofit(round(r.accuracy .* r.N_pairs), r.N_pairs);   % IC exacto de la accuracy
    % r.acc_ci_low = aci(:,1);  r.acc_ci_high = aci(:,2);
    Ts = [table(repmat(string(studies{k}), ns, 1), string(R.names(:)), ...
         'VariableNames', {'Study','Signature'}), r];
    T_sig = [T_sig; Ts];

    if isfield(R, 'pairs')
        np = size(R.pairs, 1);
        A = string(R.names(R.pairs(:,1))); A = A(:);
        Bn = string(R.names(R.pairs(:,2))); Bn = Bn(:);
        Tp = table(repmat(string(studies{k}), np, 1), A, Bn, repmat(R.n_pairs, np, 1), ...
            R.delta_acc, R.delta_ci(:,1), R.delta_ci(:,2), R.p_mcnemar, ...
            'VariableNames', {'Study','Signature_A','Signature_B','N_pairs', ...
            'delta_acc_A_minus_B','CI_boot_low','CI_boot_high','p_McNemar'});
        T_pair = [T_pair; Tp];
    end
end

writetable(T_sig,  out_file, 'Sheet', 'classification_by_signature');
writetable(T_pair, out_file, 'Sheet', 'paired_comparisons');

rmpath('utils');

%%
function out = run_forced_choice(fmri_obj, sigs, sigs_names, metric, study_name, savedir)
study = split(study_name, ':');
study = study{1};
Y    = fmri_obj.Y(:);
pos  = (Y == 1);
nsig = numel(sigs);
n    = sum(pos);

res = array2table(nan(nsig, 9), 'VariableNames', {'N_pairs','accuracy','sensitivity', ...
    'specificity','AUC','AUC_ci_low','AUC_ci_high','p_value','cohens_d_z'}, 'RowNames', sigs_names);

cols = [.7 .3 .3; .3 .5 .7; .4 .7 .4];       % un color por signatura
% cols = [.7 .3 .3; .4 .7 .4];       % un color por signatura
PE = nan(numel(Y), nsig);

create_figure(['Classification ' study_name]);
for i = 1:nsig
    sig_resampled = resample_space(sigs{i}, fmri_obj);
    PE(:,i) = canlab_pattern_similarity(fmri_obj.dat, sig_resampled.dat, metric);
    p1 = PE(pos, i); p0 = PE(~pos, i);

    rp(i) = roc_plot(PE(:,i), pos, 'twochoice', 'color', cols(i,:)); 
    hold on;
    auc_ci = bootstrap_auc_ci(p1, p0, 5000, 1);

    dif = p1 - p0;
    d = mean(dif) / std(dif); % Cohen's D

    res{i,:} = [n, rp(i).accuracy, rp(i).sensitivity, rp(i).specificity, ...
                rp(i).AUC, auc_ci(:)', rp(i).accuracy_p, d];
    rp(i).line_handle(2).LineWidth = 3;
    % Anotación sobre el plot combinado (ejecutar después de dibujar las 3 signaturas)
    if rp(i).accuracy_p < 0.001; ptxt = 'p < 0.001';
    elseif rp(i).accuracy_p < 0.01; ptxt = sprintf('p = %.3f', round(rp(i).accuracy_p, 3));
    else; ptxt = sprintf('p = %.2f', round(rp(i).accuracy_p, 2)); 
    end
    txt = sprintf('%s: acc = %.0f%%, %s', sigs_names{i}, round(rp(i).accuracy*100), ptxt);
    text(0.97, 0.18 - (i-1)*0.07, txt, 'Units', 'normalized', 'Color', cols(i,:), ...
    'FontSize', 14, 'FontWeight', 'bold', 'HorizontalAlignment', 'right', ...
    'VerticalAlignment', 'bottom', 'Interpreter', 'none');
end
hold off;
title(sprintf(study_name), 'Interpreter', 'none');
set(gca, 'FontSize', 22, 'linewidth', 2);
set(gcf, 'Color', 'w');
if strcmp(study, 'Study 9')
    set(gcf, 'Position', [100, 100, 590, 423]);
end
exportgraphics(gcf, fullfile(savedir, [replace(study, ' ', '_'), '_forced_choice.png']), 'Resolution', 300);

% --- Paired comparisons
P1 = PE(pos,:);  P0 = PE(~pos,:);
correct = P1 > P0;                                  % n x nsig
pairs = nchoosek(1:nsig, 2);
B = 5000;  bidx = randi(n, n, B);
delta = nan(size(pairs,1),1); ci = nan(size(pairs,1),2); p_mcn = nan(size(pairs,1),1);
for k = 1:size(pairs,1)
    a = pairs(k,1); b = pairs(k,2);
    ca = correct(:,a); cb = correct(:,b);
    delta(k) = mean(ca) - mean(cb);                 % en pareado = diferencia de accuracy
    db = mean(ca(bidx),1) - mean(cb(bidx),1);
    ci(k,:) = prctile(db, [2.5 97.5]);
    n10 = sum(ca & ~cb); n01 = sum(~ca & cb); m = n10 + n01;
    if m == 0, p_mcn(k) = 1; else, p_mcn(k) = min(1, 2*binocdf(min(n10,n01), m, 0.5)); end
end
out = struct('res', res, 'names', {sigs_names}, 'pairs', pairs, 'n_pairs', n, ...
             'delta_acc', delta, 'delta_ci', ci, 'p_mcnemar', p_mcn);

end