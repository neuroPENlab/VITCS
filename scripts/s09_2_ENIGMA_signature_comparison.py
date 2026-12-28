#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
s04_4_ENIGMA_signature_comparison.py

Paired comparison of VITCS vs Reddan-Threat vs Liu-SUITAS in the 26 ENIGMA-FC datasets (Reviewer 3.1).
Accuracy (correct if pattern expression > 0) and forced-choice AUC, participant-weighted and dataset-averaged,
with 95% CIs, and the paired DIFFERENCES (VITCS - other signature) with 95% CIs.

CIs: two-stage percentile bootstrap (datasets resampled with replacement, then participants within each sampled
dataset). The SAME resampled participants are used for the three signatures, so the differences are paired.
A difference whose 95% CI excludes 0 is a meaningful difference.

Input: table with one row per participant and one column per signature ('VITCS', 'Reddan-Threat', 'Liu-SUITAS'),
       e.g. pattern_expression_ENIGMA_cosine_all.xlsx (same row order / participants for the three signatures).
"""
from os.path import join
import numpy as np
import pandas as pd
import statsmodels.formula.api as smf
from scipy.stats import zscore

#%% --- Paths (TO EDIT) --------------------------------------------------------
basedir = '<PATH_TO_PROJECT>'  # <-- EDIT THIS, same as other scripts
savedir = join(basedir, 'results', 'comparison_existing_signatures');
SIGNATURES = ['VITCS', 'Reddan-Threat', 'Liu-SUITAS']
B = 5000
FINAL_DATASETS = ['Amsterdam_Visser_dataset_2', 'Amsterdam_Visser_dataset_9', 'Austin_Cisler', 'Barcelona_Soriano_dataset_1',
                  'Bielefeld_Lonsdorf_dataset_1', 'Bielefeld_Lonsdorf_dataset_2', 'Bochum_Merz_dataset_1', 'Bochum_Merz_dataset_2', 
                  'Bochum_Merz_dataset_5', 'Bochum_Merz_dataset_6', 'Columbia_Neria', 'Duke_LaBar_dataset_1', 'Duke_LaBar_dataset_2', 
                  'Harvard_McLaughlin', 'Manitoba_Greening_dataset_2', 'Melbourne_Harrison', 'Munich_Koch', 'Munster_Moeck_dataset_1', 
                  'Reading_Reekum_dataset_2', 'Royal_Tuominen_dataset_2', 'Texas_Dunsmoor', 'Ulm_Abler', 'Uppshala_Ahs', 'USP_Diniz', 
                  'Vanderbilt_Kaczkurkin']

metric = 'cosine_similarity'

#%% --- AUC (same function as in s04_2: replicates CANlab roc_plot.m) ----------------
def paired_auc(d):
    d = np.asarray(d, float)
    pos, neg = d / 2, -d / 2
    scores = np.concatenate([pos, neg])
    thr = np.linspace(scores.min(), scores.max(), min(50 * len(scores), 500))
    tpr = (pos[None, :] >= thr[:, None]).mean(1)
    fpr = (neg[None, :] >= thr[:, None]).mean(1)
    u, first = np.unique(fpr, return_index=True)
    u2 = tpr[first]
    if np.any((u == 0) & (u2 == 1)):
        return 1.0
    xd, yd = np.diff(u), np.diff(u2)
    return float(np.sum(xd * u2[:-1] + xd * yd / 2))

def estimates(groups):
    """groups: list (one per dataset) of arrays n x n_signatures. Returns accuracy and AUC, weighted and averaged."""
    n = np.array([len(g) for g in groups], float)
    acc = np.array([(g > 0).mean(0) for g in groups])
    auc = np.array([[paired_auc(g[:, j]) for j in range(g.shape[1])] for g in groups])
    return {'accuracy_weighted': 100 * (n[:, None] * acc).sum(0) / n.sum(), 'accuracy_averaged': 100 * acc.mean(0),
            'AUC_weighted': (n[:, None] * auc).sum(0) / n.sum(), 'AUC_averaged': auc.mean(0)}

#%% --- Load, filter ------------------------------------------------------------------
data_vitcs = pd.read_excel(join(basedir, 'results', 'VITCS_ENIGMA_generalization','pattern_expression_ENIGMA_VITCS_' + metric + '.xlsx'), index_col=0)
data_reddan = pd.read_excel(join(savedir, 'pattern_expression_ENIGMA_Reddan-Threat_' + metric + '.xlsx'), index_col=0)
data_suitas =pd.read_excel(join(savedir, 'pattern_expression_ENIGMA_Liu-SUITAS_' + metric + '.xlsx'), index_col=0)
data = data_vitcs.join(data_reddan['Reddan-Threat']).join(data_suitas['Liu-SUITAS'])

data = data[data['dataset'].isin(FINAL_DATASETS)]
assert data['dataset'].nunique() == 25 and len(data) == 1751
groups = [g[SIGNATURES].values for _, g in data.groupby('dataset')]

#%% --- Point estimates and paired bootstrap ----------------------------------------------
point = estimates(groups)
rng = np.random.default_rng(7)
K = len(groups)
boot = {k: np.empty((B, len(SIGNATURES))) for k in point}
for b in range(B):
    sampled = []
    for i in rng.integers(0, K, K): # select dataset
        sampled.append(groups[i][rng.integers(0, len(groups[i]), len(groups[i]))])
    for k, v in estimates(sampled).items():
        boot[k][b] = v

rows = []
for metric in point:
    for j, s in enumerate(SIGNATURES):
        lo, hi = np.percentile(boot[metric][:, j], [2.5, 97.5])
        rows.append({'metric': metric, 'comparison': s, 'estimate': point[metric][j], 'ci_low': lo, 'ci_high': hi})
    for j, s in enumerate(SIGNATURES[1:], start=1):          # paired differences: VITCS - other
        diff = boot[metric][:, 0] - boot[metric][:, j]
        lo, hi = np.percentile(diff, [2.5, 97.5])
        rows.append({'metric': metric, 'comparison': f'VITCS - {s}', 'estimate': point[metric][0] - point[metric][j],
                     'ci_low': lo, 'ci_high': hi})
table = pd.DataFrame(rows)
table.to_excel(join(savedir, 'ENIGMA_signature_comparison.xlsx'), index=False)
print(table.round(3).to_string(index=False))

#%% --- Clinical relevance: paired comparison of group effects (PTSD, OCD) -----------------
CLINICAL = {'PTSD': ['Texas_Dunsmoor', 'Columbia_Neria', 'Vanderbilt_Kaczkurkin'],
            'OCD': ['Barcelona_Soriano_dataset_1', 'USP_Diniz', 'Munich_Koch']}

def group_effects_sm(d):
    """Efecto de grupo (paciente - sano) de cada firma: firma_z ~ C(group) + C(dataset)."""
    effects = []
    for s in SIGNATURES:
        model = smf.ols(f'Q("{s}") ~ C(group) + C(dataset)', data=d).fit()
        effects.append(model.params['C(group)[T.patient]'])     # coeficiente de grupo
    return np.array(effects)                                     # un valor por firma

clin_rows = []
rng = np.random.default_rng(11)

for diagnosis, dsets in CLINICAL.items():
    sub = data[data['dataset'].isin(dsets) & data['group'].isin(['healthy', 'patient'])]
    sub = sub[['dataset', 'group'] + SIGNATURES].dropna().reset_index(drop=True)
    sub['group'] = pd.Categorical(sub['group'], categories=['healthy', 'patient'])   # referencia = healthy
    for s in SIGNATURES:
        sub[s] = zscore(sub[s])                    # misma escala para las tres firmas

    # --- 2) Posiciones de los participantes de cada dataset (para remuestrear dentro de cada uno) ---
    idx_by_ds = []
    for d in sub['dataset'].unique():
        idx_by_ds.append(np.where(sub['dataset'] == d)[0])

    # --- 3) Estimación con todos los participantes ---
    est = group_effects_sm(sub)

    # --- 4) Bootstrap: B remuestreos de participantes dentro de cada dataset ---
    boot_eff = np.empty((B, len(SIGNATURES)))
    for b in range(B):
        resampled = []
        for ix in idx_by_ds:                                         # un dataset cada vez
            resampled.append(rng.choice(ix, len(ix), replace=True))  # participantes con reemplazo
        i = np.concatenate(resampled)                                # índices remuestreados de todos los datasets
        boot_sample = sub.iloc[i].reset_index(drop=True)             # los mismos para las tres firmas (pareado)
        boot_eff[b] = group_effects_sm(boot_sample)                  # efecto de grupo de las tres firmas

    # --- 5) IC de cada firma ---
    for j, s in enumerate(SIGNATURES):
        lo, hi = np.percentile(boot_eff[:, j], [2.5, 97.5])
        clin_rows.append({'diagnosis': diagnosis, 'n': len(sub), 'comparison': s,
                          'estimate': est[j], 'ci_low': lo, 'ci_high': hi})

    # --- 6) Diferencias pareadas: VITCS - otra firma ---
    for j in range(1, len(SIGNATURES)):
        other = SIGNATURES[j]
        diff = boot_eff[:, 0] - boot_eff[:, j]                       # resta remuestreo a remuestreo
        lo, hi = np.percentile(diff, [2.5, 97.5])
        clin_rows.append({'diagnosis': diagnosis, 'n': len(sub), 'comparison': f'VITCS - {other}',
                          'estimate': est[0] - est[j], 'ci_low': lo, 'ci_high': hi})

clinical_table = pd.DataFrame(clin_rows)
clinical_table.to_excel(join(savedir, 'ENIGMA_clinical_group_effects_comparison.xlsx'), index=False)
print(clinical_table.round(3).to_string(index=False))
