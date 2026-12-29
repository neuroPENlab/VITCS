%% s06_boundary_conditions_corr.m
% -------------------------------------------------------------------
% Boundary conditions of the signatures: within-subject correlation between
% pattern expression and subjective ratings in independent datasets
% (Studies 5-8 and 10). Tests the Fisher-z correlations against zero,
% compares signatures with paired t-tests (uncorrected p), and saves
% bootstrap CIs and plots.
%
% Requires s02_train_VITCS_signature.m to have been run first.
% Dependencies: CANlab Core Tools, SPM12, Neuroimaging_Pattern_Masks,
%               Statistics and Machine Learning Toolbox
% -------------------------------------------------------------------
clear; clc;

%% User-defined paths (TO EDIT)
basedir = '<PATH_TO_PROJECT>';   % <-- EDIT THIS, same as s01_train_test_split.m
datadir = fullfile(basedir, 'data');   % <-- if necessary, EDIT THIS
% Path to study data
path_studies = '<PATH_TO_SUITAS_STUDY_DATA>';    % <-- EDIT THIS
path_reddan = '<PATH_TO_REDDAN_STUDY_DATA>';    % <-- EDIT THIS
path_baas = '<PATH_TO_BAAS_STUDY10_DATA>';

maskdir = fullfile(datadir, 'brainmask.nii');
metric = 'dot_product';

savedir = fullfile(basedir, 'results', 'Boundary_conditions');
out_file = fullfile(savedir, 'specificity_regression_results.xlsx');

%% Which analysis run
n_sigs = 3; % Change this number depending on which signatures you want to include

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

% Load studies
% --- Study 10 (Study 5)
S10 = load(fullfile(path_studies, 'Study10_Anxiety_decoder_noshock_n44_fear_discovery.mat'));
results.S5 = run_corr_plot(S10.discovery, S10.subject, sigs, sigs_names, metric, 'Study 5: fear rating task\nFear-evoking pictures', savedir);

% --- Study 1 (Study 6)
S1 = load(fullfile(path_studies, 'Study1_Anxiety_Lucy_noshock_n44.mat'));
subject = repmat(1:S1.nsub, S1.nlevel, 1);
subject = subject(:);
subject = subject(S1.sub44_label);
results.S6 = run_corr_plot(S1.rating, subject, sigs, sigs_names, metric, 'Study 6: UVTA task\nAnticipation of uncertainty shock', savedir);

% --- Study 3 (Study 7)
S3 = load(fullfile(path_studies, 'Study3_Anxiety_decoder_noshock_n50.mat'));
subject = repmat(1:S3.nsub, S3.nlevel, 1)';
subject = subject(:);
subject = subject(S3.sub50_label);
results.S7 = run_corr_plot(S3.indep, subject, sigs, sigs_names, metric, 'Study 7: UVTA task\nSubjective anxious arousal', savedir);

% --- Study 11 (Study 8)
S11 = load(fullfile(path_studies, 'Study11_Anxiety_decoder_noshock_n44_PINES_training.mat'));
results.S8 = run_corr_plot(S11.affect, S11.subject, sigs, sigs_names, metric, 'Study 8: Reappraisal task\nNegative IAPS pictures', savedir);

% --- Zhang discovery (BAAS) (Study 10)
S = load(fullfile(path_baas, 'arousal_brain_activation.mat'));
results.S10 = run_corr_plot(S.discovery, S.sub_n, sigs, sigs_names, metric, 'Study 10: Emotional video clips\nSubjective arousal', savedir);

%% Exportar resultados a Excel 
if exist(out_file, 'file'), delete(out_file); end   % evita hojas antiguas

studies = fieldnames(results);
T_sig  = table();    % una fila por estudio x signatura
T_pair = table();    % una fila por estudio x par de signaturas

for k = 1:numel(studies)
    R  = results.(studies{k});
    ns = numel(R.sigs);

    % --- Hoja 1: r within por signatura
    Tk = table(repmat(studies(k), ns, 1), R.sigs(:), R.n_used(:), R.r_mean(:), R.r_ci_boot(:,1), ...
        R.r_ci_boot(:,2), R.t(:), R.n_used(:)-1, R.p(:), R.pooled_r_p(:,1), R.pooled_r_p(:,2), ...
        'VariableNames', {'Study','Signature','N_subjects','r_within_mean', 'CI_boot_low',...
        'CI_boot_high','t','df','p', 'r_pooled','p_pooled'});
    T_sig = [T_sig; Tk];

    % --- Hoja 2: comparaciones pareadas
    np = size(R.pairs, 1);
    A = strings(np,1); B = strings(np,1);
    n_pair = nan(np,1);
    for q = 1:np
        a = R.pairs(q,1); b = R.pairs(q,2);
        ok = ~isnan(R.within_r(:,a)) & ~isnan(R.within_r(:,b));
        A(q) = R.sigs{a}; B(q) = R.sigs{b};
        n_pair(q) = sum(ok);
    end
    Tp = table(repmat(studies(k), np, 1), A, B, n_pair, R.d_mean_r(:), ...
        R.d_ci_r(:,1), R.d_ci_r(:,2), R.p_diff(:), ...
        'VariableNames', {'Study','Signature_A','Signature_B','N_subjects', ...
        'mean_diff_r_A_minus_B','CI_boot_low_r','CI_boot_high_r','p_diff'});
    T_pair = [T_pair; Tp];
end

% --- Hoja 3: r within por sujeto (formato largo)
T_subj = table();
for k = 1:numel(studies)
    R = results.(studies{k});
    [nsub_k, ns] = size(R.within_r);
    [S_idx, G_idx] = ndgrid(1:nsub_k, 1:ns);
    Ts = table(repmat(studies(k), nsub_k*ns, 1), S_idx(:), R.sigs(G_idx(:))', ...
        R.within_r(:), 'VariableNames', {'Study','Subject_index','Signature','r_within'});
    T_subj = [T_subj; Ts];
end

writetable(T_sig,  out_file, 'Sheet', 'within_r_by_signature');
writetable(T_pair, out_file, 'Sheet', 'paired_comparisons');
writetable(T_subj, out_file, 'Sheet', 'within_r_by_subject');
fprintf('Results saved in %s\n', out_file);

%%
function out = run_corr_plot(fmri_obj, subject, sigs, sigs_names, metric, study_name, savedir)
ids  = unique(subject);
nsub = numel(ids);
nsig = numel(sigs);

true_ratings = fmri_obj.Y;
predicted_ratings = nan(numel(subject), nsig);
within_subj_corrs = nan(nsub, nsig);
prediction_outcome_corr = nan(nsig, 2);

for i = 1:nsig
    sig_resampled = resample_space(sigs{i}, fmri_obj);
    predicted_ratings(:,i) = canlab_pattern_similarity(fmri_obj.dat, sig_resampled.dat, metric);
    
    % prediction-outcome corrs
    [r,p] = corr(predicted_ratings(:,i), true_ratings, 'rows', 'complete');
    prediction_outcome_corr(i,1) = r;
    prediction_outcome_corr(i,2) = p;
    
    % within-subject corrs
    for j = 1:nsub
        idx  = (subject == ids(j));
        within_subj_corrs(j, i) = corr(true_ratings(idx), predicted_ratings(idx, i), ...
            'rows', 'complete');
    end
end

% Fisher z; evita |r|=1 exactos
z = atanh(max(min(within_subj_corrs, 0.999), -0.999));

% Test global por signatura (random effects) ¿es la correlación within-subject 
% distinta de cero en la población de la que vienen estos sujetos?
p_glob = nan(nsig,1); tstat = nan(nsig,1); n_used = nan(nsig,1);
r_mean = nan(nsig,1); r_ci_boot = nan(nsig,2);
for i = 1:nsig
    ok = ~isnan(within_subj_corrs(:,i));
    zi = z(ok, i);
    ri = within_subj_corrs(ok, i);
    % inferencia (sobre z)
    [~, p_glob(i), ~, st] = ttest(zi);
    tstat(i)  = st.tstat;
    n_used(i) = numel(zi);
    % reporte (en unidades de r, media aritmética)
    r_mean(i) = mean(ri);
    bs = bootstrp(10000, @mean, ri);       % bootstrap por sujetos
    r_ci_boot(i,:) = prctile(bs, [2.5 97.5]);
end

% Comparaciones pareadas (solo sujetos válidos en ambas)
% ¿una signatura sigue mejor el rating que la otra en esta población?"
pairs = nchoosek(1:nsig, 2); d_mean_r = nan(size(pairs,1),1);
p_diff = nan(size(pairs,1),1); d_ci_r = nan(size(pairs,1),2);
for k = 1:size(pairs,1)
    a = pairs(k,1); b = pairs(k,2);
    ok = ~isnan(z(:,a)) & ~isnan(z(:,b));
    % inferencia: diferencia de z por sujeto
    dz = z(ok,a) - z(ok,b);
    [~, p_diff(k)] = ttest(dz);
    % reporte: diferencia en unidades de r
    dr = within_subj_corrs(ok,a) - within_subj_corrs(ok,b);
    bs = bootstrp(10000, @mean, dr);
    d_ci_r(k,:) = prctile(bs, [2.5 97.5]);
    d_mean_r(k) = mean(dr);
end

out = struct('sigs', {sigs_names}, 'r_mean', r_mean, 'r_ci_boot', r_ci_boot, 'p', p_glob, ...
    't', tstat, 'n_used', n_used, 'pairs', pairs, 'p_diff', p_diff, 'd_mean_r', d_mean_r, ...
    'd_ci_r', d_ci_r, 'pooled_r_p', prediction_outcome_corr, 'within_r', within_subj_corrs);

% Plot: rating real vs expresión de la signatura
levels = unique(true_ratings);
cols = [.7 .3 .3; .3 .5 .7; .4 .7 .4];       % a color per signature

% z-score de la expresión, por signatura (columna), sobre todas las imágenes
predicted_z = zscore(predicted_ratings);   % nobs x nsig

create_figure('Prediction');
hold on
for i = 1:nsig
    M = nan(nsub, numel(levels));
    for s = 1:nsub
        for l = 1:numel(levels)
            M(s,l) = mean(predicted_z(subject==ids(s) & true_ratings==levels(l), i), 'omitnan');
        end
    end
    lineplot_columns(M, 'color', cols(i,:), 'markerfacecolor', cols(i,:)*0.5 + 0.5);
    % Anotación sobre el plot combinado (ejecutar después de dibujar las 3 signaturas)
    if p_glob(i) < 0.001, ptxt = 'p < 0.001';
    elseif p_glob(i) < 0.01; ptxt = sprintf('p = %.3f', round(p_glob(i), 3));
    else; ptxt = sprintf('p = %.2f', round(p_glob(i), 2)); 
    end
    if r_mean(i) < 0.01
        txt = sprintf('%s: r = %.3f, %s', sigs_names{i}, round(r_mean(i), 3), ptxt);
    else
        txt = sprintf('%s: r = %.2f, %s', sigs_names{i}, round(r_mean(i), 2), ptxt);
    end
    text(0.03, 0.97 - (i-1)*0.07, txt, 'Units', 'normalized', 'Color', cols(i,:), ...
        'FontSize', 14, 'FontWeight', 'bold', 'VerticalAlignment', 'top', 'Interpreter', 'none');
end
xlabel('True Rating');
ylabel('Signature expression (z-score)');
title(sprintf(study_name), 'Interpreter', 'none');
set(gca, 'FontSize', 22, 'linewidth', 2, 'XTick', levels);
xlim([min(levels)-0.2 max(levels) + 0.2]);
%legend(h, sigs_names, 'Location', 'southeast', 'Box', 'off', 'Interpreter', 'none');
set(gcf, 'Color', 'w');
exportgraphics(gcf, fullfile(savedir, [replace(replace(study_name(1:8), ':', ''), ' ', '_') '_within_corr.png']), 'Resolution', 300);
end
