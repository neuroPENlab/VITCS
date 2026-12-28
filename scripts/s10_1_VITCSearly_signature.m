%% s10_1_VITCSearly_signature.m
% -------------------------------------------------------------------
% Train and validate VITCS-early, a stage-specific variant of VITCS trained 
% exclusively on the first five CS+ and CS- trials of the threat acquisition 
% phase, to examine the temporal dynamics of threat learning.
%
% From Methods: "Given the relevance of temporal dynamics in neural responses 
% during human threat conditioning [...], we developed two complementary 
% stage-specific predictive models. The VITCS-early model was trained 
% exclusively on the first five CS+ and CS- trials during threat acquisition, 
% whereas the VITCS-late model was trained on the last five CS+ and CS- trials. 
% As detailed in the Supplementary Information, performance was broadly similar 
% to that of the signature trained using all trials."
%
% This script runs the full VITCS-early pipeline, reusing the same
% shared routines as the main VITCS model (see s02, s03_1, s03_2, s05):
%   (1) training with 10-fold CV on the early-trial contrast images 
%       from the Training Set,
%   (2) validation on the independent Test Set (acquisition and
%       reversal contrasts),
%   (3) out-of-fold pattern expression across the full sample, and
%   (4) bootstrap feature-stability analysis.
%
% To run ENIGMA generalization, mediation and anxiety risk analyses:
%   (1) s04_1_generalization_ENIGMA.m and s04_2_generalization_ENIGMA_analysis.py
%       with SIGNATURE = 'VITCS_early'
%   (2) s07_mediation_analysis.m with SIGNATURE = 'VITCS_early'
%   (3) s08_anxiety_risk_analysis.py with SIGNATURE = 'VITCS_early'
%
% Dependencies: CANlab Core Tools (fmri_data, predict, roc_plot,
%               canlab_pattern_similarity), Spider Toolbox
% -------------------------------------------------------------------
clear; clc;
addpath('utils');

%% User-defined paths (TO EDIT)
basedir = '<PATH_TO_PROJECT>';   % <-- EDIT THIS, same as s01_train_test_split.m
contrastdir = '<PATH_TO_CONTRASTS>';   % <-- EDIT THIS
contrast_subpath = fullfile('REVERSAL', 'FIRST_LEVEL_REVERSAL_Half_ALL'); % <-- EDIT IF YOUR FOLDER STRUCTURE DIFFERS
savedir = fullfile(basedir, 'results', 'VITCS_early_results');   % <-- if necessary, EDIT THIS

contdirs = dir(contrastdir);
list_subj = {contdirs([contdirs.isdir]).name};
list_subj = list_subj(~ismember(list_subj, {'.', '..'}));

% For VITCS-early development and stability analysis
CSp_early_paths = fullfile(contrastdir, list_subj, contrast_subpath, '<CS+early_contrast_name>.nii'); % <-- EDIT contrast name
CSm_early_paths = fullfile(contrastdir, list_subj, contrast_subpath, '<CS-early_contrast_name>.nii'); % <-- EDIT contrast name

% For VITCS-early validation -> all trials
contrast_files_test_acq = {'<name_CS+_file>'; '<name_CS-_file>'};     % <-- EDIT THIS
contrast_names_test_acq = {'CS+', 'CS-'};
% 'CS+'/'CS-'       -> acquisition (Conditioning) contrasts

% Reversal -> all trials
contrast_files_test_rev = {'<name_newCS+_file>'; '<name_newCS-_file>'};     % <-- EDIT THIS
contrast_names_test_rev = {'newCS+', 'newCS-'};
% 'newCS+'/'newCS-' -> reversal contrasts

%% Train the VITCS-early (first five acquisition trials)
% Run training with predefined folds for the 10-fold CV, 
% to define new ones use 'new_10fold_CV', true. 
run_signature_training(basedir, CSp_early_paths, CSm_early_paths, savedir, 'VITCS-early')

%% Evaluate VITCS-early model on the Test Set
res_VITCSearly_acq  = run_test_set_validation(basedir, contrastdir, contrast_subpath, contrast_files_test_acq, ...
    contrast_names_test_acq, fullfile(savedir, 'VITCSearly_unthresholded_10foldCV.nii'), ...
    savedir, 'VITCS-early_acq.mat', true, 10000);

res_VITCSearly_rev  = run_test_set_validation(basedir, contrastdir, contrast_subpath, contrast_files_test_rev, ...
    contrast_names_test_rev, fullfile(savedir, 'VITCS-early_unthresholded_10foldCV.nii'), ...
    savedir, 'VITCS-early_rev', true, 10000);

%% VITCS-early pattern expression for CS+ and CS- across the full sample
pat_exp_all_trials = run_full_sample_xval_pattern_expression(basedir, contrastdir, contrast_subpath, ...
    contrast_files_test_acq, contrast_names_test_acq, savedir, savedir, 'VITCS-early');

% Calculate accuracy and AUC from all-trials CS+ vs CS- in the training set
res_accuracy = array2table(zeros(1, 12), 'VariableNames', {'acc', 'acc_p', 'acc_se', ...
    'sens', 'sens_ci_I', 'sens_ci_S', 'spec', 'spec_ci_I', 'spec_ci_S', 'AUC', 'AUC_ci_I', 'AUC_ci_S'});
res_accuracy.Properties.RowNames = {'early_all_trials'};
tr_set = load(fullfile(basedir, 'data', 'training_data.mat')).tr_set;
nboot = 5000;
n_subj = sum(tr_set);
rng(1); 
idx_all = randi(n_subj, nboot, n_subj);      % participants of each bootstrap sample
csp = pat_exp_all_trials{tr_set, 'CS+'}; csm = pat_exp_all_trials{tr_set, 'CS-'};
rp = roc_plot([csp; csm], [ones(length(csp), 1); zeros(length(csm), 1)], ...
    'pairedobservations', 'noboot', 'nooutput');
% IC binomial exacto por participante (igual para acc, sens y spec)
[~, acc_ci] = binofit(sum(csp > csm), numel(csp));
[auc_ci, ~] = bootstrap_auc_ci(csp, csm, nboot, 5000, idx_all);
res_accuracy{'early_all_trials', :} = [rp.accuracy*100, rp.accuracy_p, rp.accuracy_se*100, ...
    rp.sensitivity*100, acc_ci*100, rp.specificity*100, acc_ci*100, rp.AUC, auc_ci];

%% Bootstrap the VITCS-early model (using the training set)
boots = run_paired_bootstrap_encoding(basedir, CSp_early_paths, CSm_early_paths, fullfile(savedir, 'stability_encoding_maps'), ...
    'n_boot', 5000, 'C', 1, 'seed', 20261016, 'use_parallel', true, 'model_label', 'VITCS-early');