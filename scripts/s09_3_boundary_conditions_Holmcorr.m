%% s09_3_boundary_conditions_Holmcorr.m
% -------------------------------------------------------------------
% Holm correction across studies (reads classification + regression Excels)
%
% Requires s06_boundary_conditions_FC.m and s06_boundary_conditions_corr.m
% to have been run first.
% Dependencies: none (MATLAB only: readtable, writetable, groupsummary)
% -------------------------------------------------------------------
clear; clc;

%% User-defined paths (TO EDIT)
basedir = '<PATH_TO_PROJECT>';   % <-- EDIT THIS, same as s01_train_test_split.m
dir_res  = fullfile(basedir, 'results', 'Boundary_conditions');
f_cls    = fullfile(dir_res, 'specificity_classification_results.xlsx');
f_reg    = fullfile(dir_res, 'specificity_regression_results.xlsx');
out_file = fullfile(dir_res, 'specificity_results_corrected.xlsx');

% Tests on data used to develop a signature: excluded from the corrected families
insample = {'S4', 'Reddan-Threat'; 'S6', 'Liu-SUITAS'};      % {study, signature}

C1 = readtable(f_cls, 'Sheet', 'classification_by_signature');
C2 = readtable(f_cls, 'Sheet', 'paired_comparisons');
R1 = readtable(f_reg, 'Sheet', 'within_r_by_signature');
R2 = readtable(f_reg, 'Sheet', 'paired_comparisons');

%% 1) Each signature vs chance / zero (one family per signature)
vn = {'Study','Signature','Analysis','N','Effect','p'};
T1 = [table(string(C1.Study), string(C1.Signature), repmat("forced-choice", height(C1), 1), ...
            C1.N_pairs, C1.accuracy, C1.p_value, 'VariableNames', vn); ...
      table(string(R1.Study), string(R1.Signature), repmat("within-subject r", height(R1), 1), ...
            R1.N_subjects, R1.r_within_mean, R1.p, 'VariableNames', vn)];
T1.InSample = false(height(T1), 1);
for k = 1:size(insample, 1)
    T1.InSample = T1.InSample | (T1.Study == insample{k,1} & T1.Signature == insample{k,2});
end
T1.k = nan(height(T1), 1);  T1.p_holm = nan(height(T1), 1);
for s = unique(T1.Signature)'
    idx = (T1.Signature == s) & ~T1.InSample;
    T1.p_holm(idx) = holm_adjust(T1.p(idx));
    T1.k(idx) = sum(idx);
end

%% 2) Differences between signatures (one family per pair)
vn2 = {'Study','SigA','SigB','Analysis','N','Effect','p'};
T2 = [table(string(C2.Study), string(C2.Signature_A), string(C2.Signature_B), ...
            repmat("forced-choice", height(C2), 1), C2.N_pairs, C2.delta_acc_A_minus_B, ...
            C2.p_McNemar, 'VariableNames', vn2); ...
      table(string(R2.Study), string(R2.Signature_A), string(R2.Signature_B), ...
            repmat("within-subject r", height(R2), 1), R2.N_subjects, R2.mean_diff_r_A_minus_B, ...
            R2.p_diff, 'VariableNames', vn2)];
T2.Pair = T2.SigA + " vs " + T2.SigB;
T2.InSample = false(height(T2), 1);
for k = 1:size(insample, 1)
    T2.InSample = T2.InSample | (T2.Study == insample{k,1} & ...
                  (T2.SigA == insample{k,2} | T2.SigB == insample{k,2}));
end
T2.k = nan(height(T2), 1);  T2.p_holm = nan(height(T2), 1);
for s = unique(T2.Pair)'
    idx = (T2.Pair == s) & ~T2.InSample;
    T2.p_holm(idx) = holm_adjust(T2.p(idx));
    T2.k(idx) = sum(idx);
end

%% Summary and export
T1 = sortrows(T1, {'Signature','p'});  T2 = sortrows(T2, {'Pair','p'});
disp(groupsummary(T1(~T1.InSample,:), 'Signature', 'max', 'k'));
disp(groupsummary(T2(~T2.InSample,:), 'Pair', 'max', 'k'));
if exist(out_file, 'file'), delete(out_file); end
writetable(T1, out_file, 'Sheet', 'vs_chance_or_zero');
writetable(T2, out_file, 'Sheet', 'between_signatures');

function p_adj = holm_adjust(p)
p = p(:);  m = numel(p);
[ps, order] = sort(p);
p_adj = nan(m, 1);
p_adj(order) = min(1, cummax((m - (1:m)' + 1) .* ps));
end