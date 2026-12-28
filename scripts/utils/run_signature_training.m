function run_signature_training(basedir, CSp_paths, CSm_paths, output_dir, model_label, varargin)
%   Train a VITCS-family SVM signature with 10-fold CV.
%
%   RUN_SIGNATURE_TRAINING(basedir, CSp_paths, CSm_paths, output_dir, model_label)
%   RUN_SIGNATURE_TRAINING(..., 'run_sensitivity_analysis', true)
%
%   Shared training routine used for the main VITCS model (all
%   acquisition trials) and the stage-specific VITCS-early / VITCS-late
%   models (first/last five trials only) - see Methods, "Brain
%   signatures of early and late threat acquisition": "The VITCS-early
%   model was trained exclusively on the first five CS+ and CS- trials
%   during threat acquisition, whereas the VITCS-late model was trained
%   on the last five CS+ and CS- trials [...] performance was broadly
%   similar to that of the signature trained using all trials" - i.e.
%   the same training/CV procedure applies to all three models; only
%   the input contrast images differ.
%
%   INPUTS
%       basedir      - project root (same BASEDIR used by the caller)
%       CSp_paths    - cell array with all CS+ contrast paths
%       CSm_paths    - cell array with all CS- contrast paths
%       output_dir   - directory to write this model's outputs to
%       model_label  - short string used in filenames, e.g. 'VITCS',
%                       'VITCS-early', 'VITCS-late'
%
%   NAME-VALUE ARGS
%       'new_10fold_CV' (default false) - train the SVM with new folds. 
%       Only set to true for new analysis. If false, expects 
%       10fold_CV_'model_label'.mat to already exist under datadir/.
%       'run_sensitivity_analysis' (default false) - also run the C =
%           0.01/0.1/10 regularization sensitivity analysis. Only set
%           to true for the main VITCS model (Supplementary Table 2);
%           this was not repeated for the early/late variants.
%
%   Expects training_data.mat to already exist under basedir/data/.
%   
%   Dependencies: CANlab Core Tools (fmri_data, predict,
%                 canlab_pattern_similarity)

p = inputParser;
addParameter(p, 'new_10fold_CV', false, @islogical);
addParameter(p, 'run_sensitivity_analysis', false, @islogical);
parse(p, varargin{:});

new_10fold_CV = p.Results.new_10fold_CV;
run_sensitivity_analysis = p.Results.run_sensitivity_analysis;

if ~exist(output_dir, 'dir'); mkdir(output_dir); end

%% Paths
datadir = fullfile(basedir, 'data');
maskdir = fullfile(datadir, 'brainmask.nii');
path_10fold_CV = fullfile(datadir, ['10fold_CV_' model_label '.mat']);

%% Load training data and 10-fold CV assignment (if false)
tr_set = load(fullfile(datadir, 'training_data.mat')).tr_set;
n_tr_set = sum(tr_set);

training_data = fmri_data([CSp_paths(tr_set), CSm_paths(tr_set)], maskdir);
training_data.Y = [ones(sum(tr_set), 1); -ones(sum(tr_set), 1)];

if new_10fold_CV
    subject_folds = crossvalind('Kfold', n_tr_set, 10);
    sample_folds = [subject_folds, subject_folds];
    save(path_10fold_CV, 'sample_folds');
else
    sample_folds = load(path_10fold_CV).sample_folds;
end

%% Train (C = 1) and save the unthresholded weight map
[~, stats_CV_10f] = predict(training_data, 'algorithm_name', 'cv_svm', ...
    'nfolds', sample_folds, 'C', 1, 'error_type', 'mcr', 'dist_from_hyperplane_xval');
sig = stats_CV_10f.weight_obj;
sig.fullpath = fullfile(output_dir, [model_label '_unthresholded_10foldCV.nii']);
write(sig);

% Model performance and ROC plot
xval_dist_C1 = stats_CV_10f.dist_from_hyperplane_xval;
outcome_C1 = training_data.Y == 1;
figure(1)
rp = roc_plot(xval_dist_C1, outcome_C1, 'threshold', 'pairedobservations');
title('ROC plot 10-fold CV (C=1)')

% Participant-level forced-choice decisions
correct = xval_dist_C1(1:n_tr_set) > xval_dist_C1(n_tr_set+1:end);
assert(abs(mean(correct) - rp.accuracy) < 1e-10, 'Accuracy mismatch with roc_plot');
% Exact (Clopper-Pearson) 95% CI; identical for accuracy, sensitivity, specificity
[~, acc_ci] = binofit(sum(correct), n_tr_set);

% 95% CI of the AUC (participant-level bootstrap)
auc_ci = bootstrap_auc_ci(xval_dist_C1(1:n_tr_set), xval_dist_C1(n_tr_set+1:end), 5000, 1);

% Cohen's D
dif_xval_dist = stats_CV_10f.dist_from_hyperplane_xval(1:n_tr_set ...
    ) - stats_CV_10f.dist_from_hyperplane_xval(n_tr_set+1:end);
d_cv = mean(dif_xval_dist)/std(dif_xval_dist);

fprintf(['\n10-fold CV (C=1): accuracy: %.4f; sensitivity: %.4f; specificity: %.4f; ' ...
    'p-value: %.4f; AUC: %.4f; Cohens D: %.4f\n'], rp.accuracy, rp.sensitivity, ...
    rp.specificity, rp.accuracy_p, rp.AUC, d_cv);

res_table = array2table(zeros(1, 13), 'VariableNames', {'accuracy', 'acc_se', 'acc_p', ...
    'sensitivity', 'sensitivity_ci_I', 'sensitivity_ci_S', 'specificity', ...
    'specificity_ci_I', 'specificity_ci_S', 'AUC', 'AUC_ci_I', 'AUC_ci_S', 'cohens_d'});
res_table{1, :} = [rp.accuracy, rp.accuracy_se, rp.accuracy_p, rp.sensitivity, ...
    acc_ci, rp.specificity, acc_ci, rp.AUC, auc_ci, d_cv];
res_table.Properties.RowNames = {'Training set (10-fold CV)'};
writetable(res_table, fullfile(output_dir, [model_label '_CV_performance.csv']), 'WriteRowNames', true);

% Save cross-validated distance-from-hyperplane values for the ROC figure
save(fullfile(output_dir, [model_label '_roc_inputs.mat']), 'xval_dist_C1', 'outcome_C1');

% Per-fold weight objects (one trained model per left-out fold)
other_output_cv = stats_CV_10f.other_output_cv;
save(fullfile(output_dir, [model_label '_CV_10fold_weights.mat']), 'other_output_cv', 'sample_folds');

%% Optional: Regularization sensitivity analysis (Supplementary Table 2)
if run_sensitivity_analysis
    C_values = [0.01, 0.1, 1, 10];   % C=1 included so it appears as a row too, alongside 0.01/0.1/10
    n_C = numel(C_values);
 
    classifier_label = strings(n_C, 1);
    [accuracy, accuracy_se, auc, cosine_sim_to_C1] = deal(nan(n_C, 1));
    auc_ci = nan(n_C, 2);
 
    for i = 1:n_C
        C_val = C_values(i);
        classifier_label(i) = sprintf('SVM (C=%s)', num2str(C_val));
 
        if C_val == 1
            stats_this_C = stats_CV_10f; % Already trained above.
            sig_this_C = sig;
        else
            [~, stats_this_C] = predict(training_data, 'algorithm_name', 'cv_svm', ...
                'nfolds', sample_folds, 'C', C_val, 'error_type', 'mcr', ...
                'dist_from_hyperplane_xval');
            sig_this_C = stats_this_C.weight_obj;
        end
 
        % Accuracy (+/- SE) via forced-choice ROC on the CV distances.
        rp = roc_plot(stats_this_C.dist_from_hyperplane_xval, training_data.Y == 1, 'twochoice');
        accuracy(i) = rp.accuracy;
        accuracy_se(i) = rp.accuracy_se;
        auc(i) = rp.AUC;
        auc_ci(i,:) = bootstrap_auc_ci(stats_this_C.dist_from_hyperplane_xval(1:n_tr_set), ...
            stats_this_C.dist_from_hyperplane_xval(n_tr_set+1:end), 5000, 1);
        cosine_sim_to_C1(i) = canlab_pattern_similarity(sig.dat, sig_this_C.dat, 'cosine_similarity');
    end
 
    sensitivity_table = table(classifier_label, accuracy, accuracy_se, auc, auc_ci(:,1), auc_ci(:,2), cosine_sim_to_C1, ...
        'VariableNames', {'classifier', 'accuracy', 'accuracy_se', 'AUC', 'AUC_ci_I', 'AUC_ci_S', 'cosine_similarity_to_C1'});
 
    writetable(sensitivity_table, fullfile(output_dir, 'supplementary_table2_C_sensitivity.csv'));
    save(fullfile(output_dir, 'supplementary_table2_C_sensitivity.mat'), 'sensitivity_table');
    fprintf('Sensitivity analysis\n')
    disp(sensitivity_table);
end

end