#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
s03_3_ICC_early_late.py
@author: Angels Calvet-Mirabent

Consistency of VITCS expression between early and late acquisition. For each
participant, computes the CS+ minus CS- expression in each stage, then the
Pearson correlation and intraclass correlation (ICC) between stages.

Requires s03_2_full_sample_xval_pattern_expression.m to have been run first.
Dependencies: pandas, pingouin, openpyxl
"""
from os.path import join
import pandas as pd
import pingouin as pg

# --- User-defined paths (TO EDIT) -------------------------------------------
basedir = '<PATH_TO_PROJECT>'  # <-- EDIT THIS, same as other scripts
savedir = join(basedir, 'results', 'VITCS_validation')

# Load pattern expressions
pe_early = pd.read_excel(join(savedir, 'pat_exp_full_sample_xval_EARLY.xlsx'), index_col=0)
pe_late = pd.read_excel(join(savedir, 'pat_exp_full_sample_xval_LATE.xlsx'), index_col=0)


# Differential VITCS expression
diff_early = (pe_early['CS+early'] - pe_early['CS-early']).values
diff_late  = (pe_late['CS+late'] - pe_late['CS-late']).values

# Pearson correlation
res_corr = pg.corr(diff_early, diff_late, method='pearson')
res_corr.to_excel(join(savedir, 'VITCS_early_late_pearson_correlation.xlsx'))

diff = pd.DataFrame({'subject': pe_early.index, 'early': diff_early, 'late': diff_late})
# Convert to long format
diff_long = diff.melt(id_vars='subject', var_name='condition', value_name='expression')

# Calculate ICC
icc = pg.intraclass_corr(data=diff_long, targets='subject', raters='condition', ratings='expression', nan_policy='omit')
icc.to_excel(join(savedir, 'VITCS_early_late_ICC.xlsx'))
