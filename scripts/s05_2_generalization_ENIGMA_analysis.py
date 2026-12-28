#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
s05_2_generalization_ENIGMA_analysis.py
@author: Angels Calvet-Mirabent

Compute VITCS (and comparison signature) classification accuracy across the 25 harmonized datasets of the 
ENIGMA-Anxiety Fear Conditioning Group, overall and broken down by unconditioned stimulus (US) modality.

From Methods: "Model generalizability was evaluated using 25 independent datasets from the ENIGMA-Anxiety 
FC Group. [...] resulting in a final sample of 25 datasets with a total N = 1,751."

Reads the pattern-expression table produced by s05_generalization_ENIGMA.m.

Run once per signature: set SIGNATURE below and re-run.
"""

from os.path import join
import pandas as pd
from scipy.stats import rankdata, binomtest
import statsmodels.formula.api as smf
import matplotlib.pyplot as plt
import seaborn as sns
import numpy as np

#%% --- Helper functions: accuracy, AUC and confidence intervals ---------

def paired_auc(d, method='roc_plot'):
    """AUC of the paired (forced-choice) classification CS+ vs CS-, from the contrast values d (CS+ > CS-).
    method='roc_plot': replicates roc_plot.m (CANlab): trapezoidal integration of the ROC over a grid of
                       min(50 * number of scores, 500) thresholds.
    method='exact'   : Mann-Whitney AUC, P(d_i + d_j > 0), ties count 0.5 (can differ by up to ~0.02)."""
    d = np.asarray(d, float)
    n = len(d)
    if method == 'exact':
        ranks = rankdata(np.concatenate([d, -d]))
        return float((ranks[:n].sum() - n * (n + 1) / 2) / (n * n))
    pos, neg = d / 2, -d / 2
    scores = np.concatenate([pos, neg])
    thr = np.linspace(scores.min(), scores.max(), min(50 * len(scores), 500))
    tpr = (pos[None, :] >= thr[:, None]).mean(1)
    fpr = (neg[None, :] >= thr[:, None]).mean(1)
    u, first = np.unique(fpr, return_index=True)
    u2 = tpr[first]
    if np.any((u == 0) & (u2 == 1)):               # roc_plot: AUC = 1 if the two classes do not overlap
        return 1.0
    xd, yd = np.diff(u), np.diff(u2)
    return float(np.sum(xd * u2[:-1] + xd * yd / 2))

def bootstrap_auc_ci(d, B=5000, seed=1):
    """95% CI of the AUC: bootstrap of participants (each participant keeps its CS+ and CS- together)."""
    rng = np.random.default_rng(seed)
    d = np.asarray(d, float)
    aucs = [paired_auc(rng.choice(d, size=len(d), replace=True)) for _ in range(B)]
    return np.percentile(aucs, [2.5, 97.5])

def accuracy_auc_summary(d, B=5000, seed=1):
    """Accuracy (exact Clopper-Pearson 95% CI) and AUC (bootstrap 95% CI) from the contrast values d (correct if d > 0)."""
    d = np.asarray(d, float)
    d = d[~np.isnan(d)]
    k, n = int((d > 0).sum()), len(d)
    ci = binomtest(k, n).proportion_ci(confidence_level=0.95, method='exact')
    auc_lo, auc_hi = bootstrap_auc_ci(d, B=B, seed=seed)
    return {'n': n, 'k': k, 'accuracy': 100 * k / n, 'acc_ci_low': 100 * ci.low, 'acc_ci_high': 100 * ci.high,
            'AUC': paired_auc(d), 'AUC_ci_low': auc_lo, 'AUC_ci_high': auc_hi}

def weighted_and_averaged(groups):
    """Point estimates from a list with one array of contrast values d per dataset.
    participant-weighted = sum_k(n_k * m_k) / sum_k(n_k)  (for accuracy: total correct / total N);
    dataset-averaged     = mean_k(m_k); m_k = accuracy or AUC of dataset k."""
    n = np.array([len(g) for g in groups], float)
    acc = np.array([(g > 0).mean() for g in groups])
    auc = np.array([paired_auc(g) for g in groups])
    return {'acc_w': 100 * np.sum(n * acc) / n.sum(), 'acc_a': 100 * acc.mean(),
            'auc_w': np.sum(n * auc) / n.sum(), 'auc_a': auc.mean()}

def hierarchical_bootstrap(groups, B=5000, seed=1, resample_datasets=True):
    """Two-stage bootstrap, 95% percentile CIs. In each of the B samples:
      stage 1: datasets are resampled with replacement (skipped if resample_datasets=False);
      stage 2: within each sampled dataset, its participants are resampled with replacement (for accuracy this
               is equivalent to drawing the number of correct participants from a binomial(n, accuracy)).
    Returns CIs of the participant-weighted and dataset-averaged accuracy and AUC."""
    rng = np.random.default_rng(seed)
    K = len(groups)
    out = {key: np.empty(B) for key in ['acc_w', 'acc_a', 'auc_w', 'auc_a']}
    for b in range(B):
        picked = rng.integers(0, K, K) if resample_datasets else np.arange(K)
        n, acc, auc = [], [], []
        for i in picked:
            d = rng.choice(groups[i], size=len(groups[i]), replace=True)
            n.append(len(d))
            acc.append((d > 0).mean())
            auc.append(paired_auc(d))
        n, acc, auc = np.array(n, float), np.array(acc), np.array(auc)
        out['acc_w'][b] = 100 * np.sum(n * acc) / n.sum()
        out['acc_a'][b] = 100 * acc.mean()
        out['auc_w'][b] = np.sum(n * auc) / n.sum()
        out['auc_a'][b] = auc.mean()
    return {key: np.percentile(v, [2.5, 97.5]) for key, v in out.items()}

#%% --- User-defined paths (TO EDIT)
basedir = '<PATH_TO_PROJECT>'  # <-- EDIT THIS, same as other scripts

# --- Final set of 25 datasets (confirmed; matches Table 2, N = 1,751) -------
# 'dataset_num' identifiers refer to the internal numbering of the original 43 ENIGMA-Anxiety FC 
# datasets, before the >=30-participants and experimental-design exclusions described in Methods.
FINAL_DATASET_NUMS = [2, 9, 10, 12, 14, 15, 18, 19, 22, 23, 24, 25, 26,
                       28, 30, 31, 32, 33, 36, 38, 39, 40, 41, 42, 43]
assert len(FINAL_DATASET_NUMS) == 25, "Expected exactly 25 datasets"

# ---  Which signature to run mediation for ----------------------------------
SIGNATURE = "VITCS" # <-- EDIT THIS: 'VITCS' | 'Reddan-Threat' | 'Liu-SUITAS' | 'VITCS_early' | 'VITCS_late'
metric = 'cosine_similarity'

if SIGNATURE == "VITCS":
    pat_exp_path = join(basedir, 'results', 'VITCS_ENIGMA_generalization', 'pattern_expression_ENIGMA_' + SIGNATURE + '_' + metric + '.xlsx');
    savedir = join(basedir, 'results', 'VITCS_ENIGMA_generalization');
elif SIGNATURE == "Reddan-Threat":
    pat_exp_path = join(basedir, 'results', 'comparison_existing_signatures', 'pattern_expression_ENIGMA_' + SIGNATURE + '_' + metric + '.xlsx');
    savedir = join(basedir, 'results', 'comparison_existing_signatures');
elif SIGNATURE == "Liu-SUITAS":
    pat_exp_path = join(basedir, 'results', 'comparison_existing_signatures', 'pattern_expression_ENIGMA_' + SIGNATURE + '_' + metric + '.xlsx');
    savedir = join(basedir, 'results', 'comparison_existing_signatures');
elif SIGNATURE == "VITCS_early":
    pat_exp_path = join(basedir, 'results', 'VITCS_early_results', 'pattern_expression_ENIGMA_' + SIGNATURE + '_' + metric + '.xlsx');
    savedir = join(basedir, 'results', 'VITCS_early_results');
elif SIGNATURE == "VITCS_late":
    pat_exp_path = join(basedir, 'results', 'VITCS_late_results', 'pattern_expression_ENIGMA_' + SIGNATURE + '_' + metric + '.xlsx');
    savedir = join(basedir, 'results', 'VITCS_late_results');
else:
    print("That's not a valid signature.")

# US modality coding.
# US_type is coded 0 = electric shock, 1 = auditory: the thermal-US dataset was intentionally left as NaN 
# in the shared metadata (not a missing-data artifact), so treating NaN as 'thermal' here is correct.
US_MODALITY_MAP = {0: 'electric_shock', 1: 'auditory'}
US_MODALITY_NAN_FALLBACK = 'thermal'

#%% --- Load data and apply the confirmed 25-dataset filter --------------------
data = pd.read_excel(pat_exp_path, index_col=0)
if SIGNATURE not in data.columns:
    raise KeyError(f"Column '{SIGNATURE}' not found in the pattern expression table: {pat_exp_path}")
data.insert(6, 'dataset_num', 0)
for n, dataset_name in enumerate(data.dataset.unique()):
    data.loc[data['dataset'] == dataset_name, 'dataset_num'] = n+1

data = data[data['dataset_num'].isin(FINAL_DATASET_NUMS)]
assert data['dataset'].nunique() == 25, f"Expected 25 unique datasets after filtering, found {data['dataset'].nunique()}"
assert len(data) == 1751, f"Expected N = 1,751 after filtering, found N = {len(data)}"

#%% --- US modality label per participant ---------------------------------------
data['us_modality'] = data['US_type'].map(US_MODALITY_MAP)
data.loc[data['US_type'].isna(), 'us_modality'] = US_MODALITY_NAN_FALLBACK
 
#%% --- Accuracy per signature, participant-weighted, dataset-averaged and by US modality ----------------------
# As the contrast analysed is CS+>CS-, correct if pattern expression > 0
accuracy_table = pd.DataFrame(columns=['N', 'accuracy', 'acc_ci_low', 'acc_ci_high', 'AUC', 'AUC_ci_low', 'AUC_ci_high', 'ci_basis'], 
                              index=['participant-weighted'] + list(data['us_modality'].unique()) + ['bydataset'])

# (1) participant-weighted (all 1,898 participants pooled)
# 95% CI: two-stage bootstrap (5,000 samples): datasets resampled with replacement, then participants resampled
# with replacement within each sampled dataset; percentile intervals.
pe_all = [g[SIGNATURE].values for _, g in data.groupby('dataset')]
acc_auc_all = weighted_and_averaged(pe_all)
ci_all = hierarchical_bootstrap(pe_all)
accuracy_table.loc['participant-weighted', :] = [len(data), acc_auc_all['acc_w'], *ci_all['acc_w'], acc_auc_all['auc_w'], *ci_all['auc_w'],
                                    'datasets + participants']
accuracy_table.loc['bydataset', :] = [data['dataset'].nunique(), acc_auc_all['acc_a'], *ci_all['acc_a'], acc_auc_all['auc_a'], *ci_all['auc_a'], 
                                      'datasets + participants']

# By US modality: same estimates, but datasets are kept fixed (1-4 datasets cannot be resampled),
# so the CI only reflects the sampling of participants within datasets.
for modality in data['us_modality'].unique():
    subset = data[data['us_modality'] == modality]
    pe_mod = [g[SIGNATURE].values for _, g in subset.groupby('dataset')]
    acc_auc_mod = weighted_and_averaged(pe_mod)
    ci_mod = hierarchical_bootstrap(pe_mod, resample_datasets=False) # =resample
    accuracy_table.loc[modality, :] = [len(subset), acc_auc_mod['acc_w'], *ci_mod['acc_w'], acc_auc_mod['auc_w'], 
                                       *ci_mod['auc_w'], 'participants (datasets fixed)'] 
    
accuracy_table.index.name = SIGNATURE
accuracy_table.to_excel(join(savedir, 'ENIGMA_' + SIGNATURE + '_accuracy_AUC.xlsx'))
print(accuracy_table)
data['correct'] = (data[SIGNATURE] > 0).astype(int)

# ----- Per-dataset table ---------------
def summarize_diagnosis(x):
    diagnoses = x.dropna().astype(str).unique()
    diagnoses = ['healthy' if d.strip().lower() == 'not applicable' else d.strip() for d in diagnoses]
    return ', '.join(diagnoses)

dataset_summary = (data.groupby('dataset', dropna=False)
                   .agg(country=('country', 'first'), n=('dataset', 'size'), n_female=('sex', lambda x: (x == 1).sum()), 
                        age_mean=('age', 'mean'), age_sd=('age', 'std'), diagnosis=('diagnosis', summarize_diagnosis), 
                        CS_type=('CS_type', 'first'), US_type=('US_type', 'first'), pair_rate=('pair_rate', 'first'), 
                        accuracy=('correct', 'mean')).reset_index())

# Accuracy (exact Clopper-Pearson CI) and AUC (participant-level bootstrap CI, 5,000 samples) per dataset
ds_stats = pd.DataFrame([{'dataset': name, **accuracy_auc_summary(g[SIGNATURE].values)} for name, g in data.groupby('dataset', dropna=False)])
dataset_summary = dataset_summary.merge(ds_stats[['dataset', 'k', 'acc_ci_low', 'acc_ci_high', 'AUC', 'AUC_ci_low', 'AUC_ci_high']],
                                        on='dataset', how='left', validate='one_to_one')

dataset_summary['US_type'] = dataset_summary['US_type'].map({0: 'electric_shock', 1: 'auditory'}).fillna('thermal')
dataset_summary['accuracy'] *= 100
dataset_summary = dataset_summary.sort_values(by=['dataset'], key=lambda col: col.str.lower())
dataset_summary.index = np.arange(1, 26)
dataset_summary.to_excel(join(savedir, 'ENIGMA_' + SIGNATURE + '_accuracy_bydataset.xlsx'))

#%% --- Clinical relevance PTSD and OCD datasets ----------------------
# PTSD
#     Texas_Dunsmoor
#     Columbia_Neria
#     Vanderbilt_Kaczkurkin
# OCD
#     Barcelona_Soriano_dataset_1
#     USP_Diniz
#     Munich_Koch

clinical_datasets = {'PTSD': ['Texas_Dunsmoor', 'Columbia_Neria', 'Vanderbilt_Kaczkurkin'],
                     'OCD': ['Barcelona_Soriano_dataset_1', 'USP_Diniz','Munich_Koch']}
results = []
for diagnosis, dataset_list in clinical_datasets.items():
    sub = data[data['dataset'].isin(dataset_list)][['dataset', 'group', SIGNATURE]].dropna(subset=['group', SIGNATURE]).copy()

    # Healthy as referential group
    sub['group'] = pd.Categorical(sub['group'], categories=['healthy', 'patient'])

    # Linear model adjusted for dataset
    model = smf.ols(f'Q("{SIGNATURE}") ~ C(group) + C(dataset)', data=sub).fit()

    term = 'C(group)[T.patient]'
    ci = model.conf_int().loc[term]
    
    # Cohen's d adjusted
    diff = model.params[term]
    d_adj = diff / np.sqrt(model.mse_resid)

    results.append({'diagnosis': diagnosis, 'n': len(sub), 'n_healthy': (sub['group'] == 'healthy').sum(), 
                    'n_patient': (sub['group'] == 'patient').sum(), 'coef': round(model.params[term], 3), 'std_err': round(model.bse[term], 3), 
                    'tvalue': round(model.tvalues[term], 3), 'pvalue': round(model.pvalues[term], 3), 'd_adj': round(d_adj, 3), 
                    'CI95_low': round(ci.iloc[0], 3), 'CI95_high': round(ci.iloc[1], 3)})
    
    fig, ax = plt.subplots(1, 1)
    sns.barplot(data=sub, x='group', y=SIGNATURE, order=['healthy', 'patient'], palette='husl', ax=ax)
    ax.set_ylabel(SIGNATURE + ' pattern expression\ncosine similarity')
    ax.set_title(f'{diagnosis}')
    ax.grid(axis='y', linestyle='--', alpha=0.5)
    plt.tight_layout()
    plt.show()

results = pd.DataFrame(results)
results.to_excel(join(savedir, 'ENIGMA_' + SIGNATURE + '_clinical_relevance.xlsx'))
