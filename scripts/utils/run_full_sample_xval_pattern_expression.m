function res_pat_exp = run_full_sample_xval_pattern_expression(basedir, contrastdir, contrast_subpath, ...
    contrast_files, contrast_names, sigdir, output_dir, model_label)
%   Pattern expression (CS+/CS-) for the full sample (training + test subjects).
%
%   RUN_FULL_SAMPLE_XVAL_PATTERN_EXPRESSION(basedir, contrastdir, contrast_subpath, ...
%   contrast_files, contrast_names, sigdir, output_dir, model_label)
%
%   For each training-set subject, pattern expression is computed using the weight 
%   map from the 10-fold CV fold that LEFT THAT SUBJECT OUT (out-of-fold prediction), 
%   so no subject's value comes from a model trained on them. Test-set subjects use 
%   the full trained model directly.
%
%   INPUTS
%       basedir          - project root
%       contrastdir      - directory containing one subfolder per subject with 
%                          that subject's first-level contrast images
%       contrast_subpath - subfolder path (relative to each subject's folder in 
%                          contrastdir) where the contrast images live, e.g.
%                          fullfile('REVERSAL', 'FIRST_LEVEL_REVERSAL_Half_ALL')
%       contrast_files   - cell array of contrast image filenames (without extension) 
%                          to compute pattern expression for, e.g. {'CS+'; 'CS-'}
%       contrast_names   - cell array of column names (same length/order as 
%                          contrast_files), e.g. {'CS+', 'CS-'}
%       sigdir           - directory with <model_label>_unthresholded_10foldCV.nii and
%                          <model_label>_CV_10fold_weights.mat
%       output_dir       - directory to write pat_exp_full_sample_xval.xlsx to
%                          if 'false' do not save
%       model_label      - 'VITCS', 'VITCS-early', 'VITCS-late', etc
%
%   OUTPUT
%       res_pat_exp - table (participants x contrasts) with pattern expression
%
%   Dependencies: CANlab Core Tools (fmri_data, canlab_pattern_similarity)

%% Paths
datadir = fullfile(basedir, 'data');
maskdir = fullfile(datadir, 'brainmask.nii');

metric = 'dot_product';

contdirs = dir(contrastdir);
list_subj = {contdirs([contdirs.isdir]).name};
list_subj = list_subj(~ismember(list_subj, {'.', '..'}));

%% Load subject data, train/test split, and per-fold model weights 
tr_set = load(fullfile(datadir, 'training_data.mat')).tr_set;

cv_weights = load(fullfile(sigdir, [model_label '_CV_10fold_weights.mat'])); % other_output_cv, sample_folds
sig = fmri_data(fullfile(sigdir, [model_label '_unthresholded_10foldCV.nii']), maskdir);

%% Compute out-of-fold (training) / full-model (test) pattern expression
res_pat_exp = array2table(nan(length(list_subj), length(contrast_files)), 'VariableNames', contrast_names);
res_pat_exp.Properties.RowNames = list_subj;

fold_counter = 1;   % index into sample_folds/other_output_cv, increments only for training subjects
for s = 1:length(list_subj)
    subj = list_subj{s};

    if tr_set(s) == 1 % Training data
        this_fold = cv_weights.sample_folds(fold_counter, 1);
        sig_xval = fmri_data(maskdir);
        sig_xval.dat = cv_weights.other_output_cv{this_fold, 1};
        fold_counter = fold_counter + 1;
    else % Test data
        sig_xval = sig;
    end
    % Pattern expression per each contrast file
    for c = 1:length(contrast_files)
        path_img = fullfile(contrastdir, subj, contrast_subpath, [contrast_files{c} '.nii']);
        data_obj = fmri_data(path_img, maskdir);
        res_pat_exp{subj, contrast_names{c}} = canlab_pattern_similarity(data_obj.dat, sig_xval.dat, metric);
    end
end

%% Save results
if ~strcmp(output_dir, 'false')
    writetable(res_pat_exp, fullfile(output_dir, 'pat_exp_full_sample_xval.xlsx'), 'WriteRowNames', true);
end

end