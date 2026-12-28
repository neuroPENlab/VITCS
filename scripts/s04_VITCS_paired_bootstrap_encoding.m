%% s04_VITCS_paired_bootstrap_encoding.m
% -------------------------------------------------------------------
% (1) Identify brain regions that most reliably contribute to the VITCS
% threat vs. safety classification, using bootstrap resampling.
%
% (2) Computes the encoding (forward-model) pattern of the VITCS
%    (Haufe et al., 2014) and its bootstrap inference in the same loop.
%
% Also run for VITCS-early / VITCS-late, which used the same image-level 
% bootstrap.
%
% Dependencies: CANlab Core Tools, Spider Toolbox, Statistics Toolbox
% -------------------------------------------------------------------
clear; clc;
addpath('utils');

%% User-defined paths (TO EDIT)
basedir = '<PATH_TO_PROJECT>';   % <-- EDIT THIS, same as s01_train_test_split.m
contrastdir = '<PATH_TO_CONTRASTS>';   % <-- EDIT THIS
contrast_subpath = fullfile('REVERSAL', 'FIRST_LEVEL_REVERSAL_Half_ALL'); % <-- EDIT IF NEEDED
savedir = fullfile(basedir, 'results', 'VITCS_development', 'stability_encoding_maps');

contdirs = dir(contrastdir);
list_subj = {contdirs([contdirs.isdir]).name};
list_subj = list_subj(~ismember(list_subj, {'.', '..'}));

CSp_paths = fullfile(contrastdir, list_subj, contrast_subpath, '<CS+_contrast_name>.nii'); % <-- EDIT
CSm_paths = fullfile(contrastdir, list_subj, contrast_subpath, '<CS-_contrast_name>.nii'); % <-- EDIT

%% Main VITCS model
summary = run_paired_bootstrap_encoding(basedir, CSp_paths, CSm_paths, savedir, ...
    'n_boot', 5000, 'C', 1, 'seed', 20261016, 'use_parallel', true, 'model_label', 'VITCS');

rmpath('utils');
