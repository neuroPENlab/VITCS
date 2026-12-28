%% s03_2_full_sample_xval_pattern_expression.m
% -------------------------------------------------------------------
% Compute VITCS pattern expression for the FULL sample (N=172, training
% + test subjects together) using a leave-one-fold-out approach for
% training subjects, so that no subject's pattern expression is
% computed from a model that included them in its own training.
%
% For each training-set subject, VITCS expression is computed using the
% weight map from the 10-fold CV fold that LEFT THAT SUBJECT OUT (i.e.
% out-of-fold prediction, same principle as cross-validated accuracy).
% For test-set subjects (never used in any training fold), the full
% trained model is used directly.
%
% Shared input for 07_mediation_analysis.m, 08_anxiety_risk_analysis.py,
% and 09_comparison_existing_signatures.m (Table 4's "Total Sample
% Discrimination" row).
%
% Dependencies: CANlab Core Tools (fmri_data, canlab_pattern_similarity)
% -------------------------------------------------------------------
clear; clc;
addpath('utils');

%% User-defined paths (TO EDIT)
% basedir = '<PATH_TO_PROJECT>';   % <-- EDIT THIS, same as s01_train_test_split.m
% contrastdir = '<PATH_TO_CONTRASTS>';   % <-- EDIT THIS
basedir = '/Users/acalvet/Repositories/VITCS_NEW_REVIEW';   % <-- EDIT THIS, same as s01_train_test_split.m
contrastdir = '/Users/acalvet/Documents/MVPA_FISAX/DATA/contrasts_brainmask';   % <-- EDIT THIS

contrast_subpath = fullfile('REVERSAL', 'FIRST_LEVEL_REVERSAL_Half_ALL'); % <-- EDIT IF YOUR FOLDER STRUCTURE DIFFERS

sigdir  = fullfile(basedir, 'results', 'VITCS_development');   % where 02_train_VITCS_signature.m wrote its outputs
savedir = sigdir;   % <-- if necessary, EDIT THIS

%% Apply VITCS model to the full sample (cross-validated) -> all trials
contrast_files = {'<name_CS+_file>'; '<name_CS-_file>'};     % <-- EDIT THIS
contrast_names = {'CS+', 'CS-'};
% 'CS+'/'CS-'   -> acquisition (Conditioning) contrasts

patexp = run_full_sample_xval_pattern_expression(basedir, contrastdir, contrast_subpath, ...
    contrast_files, contrast_names, sigdir, savedir, 'VITCS');

%% Apply VITCS model to the full sample (cross-validated) -> early and late stages
% Early
% contrast_files = {'<name_CS+early_file>'; '<name_CS-early_file>'};     % <-- EDIT THIS
contrast_files = {'con_0013_mask'; 'con_0015_mask'};     % <-- EDIT THIS
contrast_names = {'CS+early', 'CS-early'};
patexp_early = run_full_sample_xval_pattern_expression(basedir, contrastdir, contrast_subpath, ...
    contrast_files, contrast_names, sigdir, 'false', 'VITCS');

% Late
% contrast_files = {'<name_CS+late_file>'; '<name_CS-late_file>'};     % <-- EDIT THIS
contrast_files = {'con_0014_mask'; 'con_0016_mask'};     % <-- EDIT THIS
contrast_names = {'CS+late', 'CS-late'};
patexp_late = run_full_sample_xval_pattern_expression(basedir, contrastdir, contrast_subpath, ...
    contrast_files, contrast_names, sigdir, 'false', 'VITCS');


res_accuracy = array2table(zeros(2, 12), 'VariableNames', {'acc', 'acc_p', 'acc_se', ...
    'sens', 'sens_ci_I', 'sens_ci_S', 'spec', 'spec_ci_I', 'spec_ci_S', 'AUC', 'AUC_ci_I', 'AUC_ci_S'});
res_accuracy.Properties.RowNames = {'early', 'late'};

tr_set = load(fullfile(basedir, 'data', 'training_data.mat')).tr_set;
nboot = 5000;
n_subj = sum(tr_set);
rng(1); 
idx_all = randi(n_subj, nboot, n_subj);      % participants of each bootstrap sample

% Early
csp_early = patexp_early{tr_set, 'CS+early'};
csm_early = patexp_early{tr_set, 'CS-early'};
rp_early = roc_plot([csp_early; csm_early], [ones(length(csp_early), 1); zeros(length(csm_early), 1)], ...
    'twochoice', 'noboot', 'nooutput');
% IC binomial exacto por participante (igual para acc, sens y spec)
[~, acc_ci_early] = binofit(sum(csp_early > csm_early), numel(csp_early));
[auc_ci_early, ~] = bootstrap_auc_ci(csp_early, csm_early, nboot, 5000, idx_all);
res_accuracy{'early', :} = [rp_early.accuracy*100, rp_early.accuracy_p, rp_early.accuracy_se*100, ...
    rp_early.sensitivity*100, acc_ci_early*100, rp_early.specificity*100, ...
    acc_ci_early*100, rp_early.AUC, auc_ci_early];

% Late
csp_late = patexp_late{tr_set, 'CS+late'};
csm_late = patexp_late{tr_set, 'CS-late'};
rp_late = roc_plot([csp_late; csm_late], [ones(length(csp_late), 1); zeros(length(csm_late), 1)], ...
    'twochoice', 'noboot', 'nooutput');
% IC binomial exacto por participante (igual para acc, sens y spec)
[~, acc_ci_late] = binofit(sum(csp_late > csm_late), numel(csp_late));
[auc_ci_late, ~] = bootstrap_auc_ci(csp_late, csm_late, nboot, 5000, idx_all);
res_accuracy{'late', :} = [rp_late.accuracy*100, rp_late.accuracy_p, rp_late.accuracy_se*100, ...
    rp_late.sensitivity*100, acc_ci_late*100, rp_late.specificity*100, ...
    acc_ci_late*100, rp_late.AUC, auc_ci_late];

n01 = sum(~(csp_early > csm_early) & (csp_late > csm_late));  % i wrong, j right
n10 = sum((csp_early > csm_early) & ~(csp_late > csm_late));  % i right, j wrong
p = min(1, binocdf(min(n01, n10), n01 + n10, 0.5) * 2);

fprintf("\nMc Nemar's exact test (early vs late): n01 = %.5f; n10 = %.5f; p = %.5f\n", n01, n10, p);