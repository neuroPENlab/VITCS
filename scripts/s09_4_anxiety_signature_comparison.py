#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Created on Thu Oct 22 11:49:11 2026

@author: acalvet
"""
from os.path import join
import pandas as pd
import statsmodels.formula.api as smf

basedir = '/Users/acalvet/Repositories/VITCS_NEW_REVIEW'

# no tindrem els patterns en un mateix!
pat_exp_other_path = join(basedir, 'results', 'comparison_existing_signatures', 'pat_exp_full_sample_all_signatures.xlsx') # from 04d
questionnaire_path = '<PATH_TO_QUESTIONNAIRE_SCORES>'    # <-- EDIT THIS: table with STAI_T_A and SCSR_P_A columns per participant
pc1_path = join(basedir, 'data', 'pc1_anxiety_risk.xlsx')
savedir = join(basedir, 'results', 'comparison_existing_signatures');

signatures = ['VITCS', 'Reddan-Threat', 'Liu-SUITAS']
conditions = {'CS+': ['CS+'], 'CS-': ['CS-'], 'joint': ['CS+', 'CS-']}
all_cols = [f'{s}_{c}' for s in signatures for c in ['CS+', 'CS-']]

# ---------- 1) Load data ----------
questionnaires = pd.read_excel(questionnaire_path, index_col=0)
pat = pd.read_excel(pat_exp_other_path, index_col=0)
pat.index = pat.index.str.replace('sub-', '', regex=True)
pc1 = pd.read_excel(pc1_path, index_col=0)
pc1.index = pc1.index.str.replace('sub-', '', regex=True)

# Questionnaires data
data_anx = pat.loc[:,all_cols].copy()
data_anx['anxiety_risk'] = pc1['anxiety_risk']
data_anx[['age', 'sex']] = questionnaires[['Age_A', 'Sex']]
data_anx = data_anx.dropna()

def unique_contribution(d, cols, y='anxiety_risk', covars=('age', 'sex')):
    terms = [f'Q("{c}")' for c in cols] + list(covars)
    full = smf.ols(f'{y} ~ {" + ".join(terms)}', data=d).fit()
    rows = []
    for c in cols:
        rhs = " + ".join(t for t in terms if t != f'Q("{c}")')
        reduced = smf.ols(f'{y} ~ {rhs}', data=d).fit()
        F, p, _ = full.compare_f_test(reduced)
        rows.append({'term': c, 'delta_R2': full.rsquared - reduced.rsquared,
                     'F': F, 'p': p, 'df_resid': int(full.df_resid)})
    return pd.DataFrame(rows)


results = []
for sigs in (signatures[:2], signatures):
    for label, conds in conditions.items():
        cols = [f'{s}_{c}' for s in sigs for c in conds]
        results.append(unique_contribution(data_anx, cols).assign(condition=label, n_signatures=len(sigs)))

pd.concat(results).to_excel(join(savedir, 'anxiety_unique_contribution.xlsx'), index=False)