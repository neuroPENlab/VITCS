#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
s08_anxiety_risk_analysis.py
@author: Angels Calvet-Mirabent

Test whether VITCS pattern expression differs between individuals at high vs. low risk for anxiety, 
using a composite anxiety-risk score.

From Methods: "To derive a composite index of anxiety risk, scores from the STAI-T and the SPSRQ-P were 
first standardized and then subjected to principal component analysis (PCA). The first principal component 
captured shared variance between the two measures (80%) and was used as a composite anxiety-risk score. 
Participants were subsequently divided into upper (high-risk; n = 57) and lower (low-risk; n = 57) 
tertiles based on this composite score. VITCS pattern expression values were computed as the dot product 
between the VITCS weight map and individual whole-brain activation maps for CS+ and CS- trials."

Run once per signature: set SIGNATURE below and re-run.
"""
import os
from os.path import join
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import seaborn as sns
from scipy.stats import ttest_ind, pearsonr
import pingouin as pg
import statsmodels.formula.api as smf
import statsmodels.api as sm
import patsy
from sklearn.decomposition import PCA
from sklearn.preprocessing import StandardScaler

# --- User-defined paths (TO EDIT) -------------------------------------------
basedir = '<PATH_TO_PROJECT>'  # <-- EDIT THIS, same as other scripts
datadir = join(basedir, 'data')

questionnaire_path = '<PATH_TO_QUESTIONNAIRE_SCORES>'    # <-- EDIT THIS: table with STAI_T_A and SCSR_P_A columns per participant

# ---  Which signature to run mediation for ----------------------------------
SIGNATURE = "VITCS" # <-- EDIT THIS: 'VITCS' | 'Reddan-Threat' | 'Liu-SUITAS' | 'VITCS_early' | 'VITCS_late'

if SIGNATURE == "VITCS":
    pat_exp_path = join(basedir, 'results', 'VITCS_development', 'pat_exp_full_sample_xval.xlsx'); # from s03_2
    pat_exp_col = ['CS+', 'CS-'];
    savedir = join(basedir, 'results', 'VITCS_anxiety_risk');
elif SIGNATURE == "Reddan-Threat":
    pat_exp_path = join(basedir, 'results', 'comparison_existing_signatures', 'pat_exp_full_sample_all_signatures.xlsx'); # from s09_1
    pat_exp_col = ['Reddan-Threat_CS+', 'Reddan-Threat_CS-'];
    savedir = join(basedir, 'results', 'comparison_existing_signatures');
elif SIGNATURE == "Liu-SUITAS":
    pat_exp_path = join(basedir, 'results', 'comparison_existing_signatures', 'pat_exp_full_sample_all_signatures.xlsx'); # from s09_1
    pat_exp_col = ['Liu-SUITAS_CS+', 'Liu-SUITAS_CS-'];
    savedir = join(basedir, 'results', 'comparison_existing_signatures');
elif SIGNATURE == "VITCS_early":
    pat_exp_path = join(basedir, 'results', 'VITCS_early_results', 'pat_exp_full_sample_xval.xlsx'); # from s10_1
    pat_exp_col = ['CS+', 'CS-'];
    savedir = join(basedir, 'results', 'VITCS_early_results');
elif SIGNATURE == "VITCS_late":
    pat_exp_path = join(basedir, 'results', 'VITCS_late_results', 'pat_exp_full_sample_xval.xlsx'); # from s10_2
    pat_exp_col = ['CS+', 'CS-'];
    savedir = join(basedir, 'results', 'VITCS_late_results');
else:
    print("That's not a valid signature.")

os.makedirs(savedir, exist_ok=True)

#%% Load data -------------------------------------------------------------------
patexp = pd.read_excel(pat_exp_path, index_col=0)
var = pd.read_excel(questionnaire_path, index_col=0).add_prefix("sub-", axis=0)

#%% PCA: composite anxiety-risk score (STAI-T + SPSRQ-P) -------------------------
var_used = ['STAI_T_A', 'SCSR_P_A']
col_name = 'anxiety_risk'

if not os.path.exists(join(datadir, 'pc1_anxiety_risk.xlsx')):
    data_used = var.loc[:, var_used]
    data_used = data_used.dropna()
    data_used = data_used.loc[patexp.index, :]
    
    # Data normalization
    scaler = StandardScaler()
    data_scaled = pd.DataFrame(data=scaler.fit_transform(data_used), columns=data_used.columns, index=data_used.index)
    
    # Define PCA
    pca95 = PCA(n_components=0.95)
    pca = pca95.fit_transform(data_scaled)
    
    res_pca = pd.DataFrame(pca[:, 0], index=data_used.index, columns=[col_name])
    
    # Explained variance
    plt.figure(figsize=(8, 5))
    plt.bar(range(1, pca.shape[1] + 1), pca95.explained_variance_ratio_, alpha=0.5, align='center', label='individual explained variance')
    plt.step(range(1, pca.shape[1] + 1), pca95.explained_variance_ratio_.cumsum(), where='mid', label='cumulative explained variance')
    for i, value in enumerate(pca95.explained_variance_ratio_):
        plt.text(i + 1, value + 0.01, f"{value:.2f}", ha='center', fontsize=16)
    plt.ylabel('Explained variance ratio', fontsize=19)
    plt.xlabel('Principal components', fontsize=19)
    plt.title('Explained variance', fontsize=20)
    plt.legend(loc='best', fontsize=16)
    plt.xticks(fontsize=17)
    plt.yticks(fontsize=17)
    plt.show()
    
    # Contribution of each original variable to PC1
    plt.figure(figsize=(8, 5))
    plt.bar(list(data_used.columns), pca95.components_[0])
    plt.xlabel('Original features', fontsize=19)
    plt.ylabel('Contribution', fontsize=18)
    plt.title('Contribution of original features to PC1', fontsize=19)
    new_labels = ['STAI-T', 'SPSRQ-P']
    plt.xticks(ticks=range(len(new_labels)), labels=new_labels, fontsize=17)
    plt.yticks(fontsize=17)
    plt.show()
    
    # Principal component 1 (PC1) distribution
    sns.distplot(pca[:, 0])
    plt.xlabel('PC1 value')
    plt.ylabel('Number of Cases')
    plt.title(f'Distribution of PC1 {col_name}, N = {data_scaled.shape[0]}')
    plt.show()
    
    # Save result
    res_pca.to_excel(join(datadir, 'pc1_anxiety_risk.xlsx'))

else:
    res_pca = pd.read_excel(join(datadir, 'pc1_anxiety_risk.xlsx'), index_col=0)

#%% Merge PC1 anxiety-risk score with pattern expression --------------------------
patexp_used = patexp.merge(var[['Age_A', 'Sex']], left_index=True, right_index=True).merge(res_pca[col_name], left_index=True, right_index=True)
patexp_used = patexp_used.dropna()
patexp_used.to_excel(join(savedir, col_name + '_patexp.xlsx'))

# Continuous correlation between anxiety-risk score and VITCS pattern expression
patexp_used['CS+_CS-'] = patexp_used[pat_exp_col[0]] - patexp_used[pat_exp_col[1]]

r_csplus = pearsonr(patexp_used[col_name], patexp_used[pat_exp_col[0]])
r_csminus = pearsonr(patexp_used[col_name], patexp_used[pat_exp_col[1]])
r_csp_csm = pearsonr(patexp_used[col_name], patexp_used['CS+_CS-'])
print(f"Pearson correlation anxiety_risk vs {SIGNATURE} CS+: r={r_csplus[0]:.3f}, p={r_csplus[1]:.4f}")
print(f"Pearson correlation anxiety_risk vs {SIGNATURE} CS-: r={r_csminus[0]:.3f}, p={r_csminus[1]:.4f}")
print(f"Pearson correlation anxiety_risk vs {SIGNATURE} CS+ - CS-: r={r_csp_csm[0]:.3f}, p={r_csp_csm[1]:.4f}")

r_csplus_cov = pg.partial_corr(data=patexp_used, x=col_name, y=pat_exp_col[0], covar=['Age_A', 'Sex'], method='pearson')
r_csminus_cov = pg.partial_corr(data=patexp_used, x=col_name, y=pat_exp_col[1], covar=['Age_A', 'Sex'], method='pearson')
r_csp_csm_cov = pg.partial_corr(data=patexp_used, x=col_name, y='CS+_CS-', covar=['Age_A', 'Sex'], method='pearson')
print('Partial pearson correlation anxiety_risk vs ' + SIGNATURE + ' CS+: r=' + str(round(r_csplus_cov.r.iloc[0],3)) + ', p=' + str(round(r_csplus_cov['p-val'].iloc[0],3)))
print('Partial pearson correlation anxiety_risk vs ' + SIGNATURE + ' CS-: r=' + str(round(r_csminus_cov.r.iloc[0],3)) + ', p=' + str(round(r_csminus_cov['p-val'].iloc[0],3)))
print('Partial pearson correlation anxiety_risk vs ' + SIGNATURE + ' CS+ - CS-: r=' + str(round(r_csp_csm_cov.r.iloc[0],3)) + ', p=' + str(round(r_csp_csm_cov['p-val'].iloc[0],3)))

res_correlation = pd.DataFrame([{'Analysis': 'Pearson', 'Condition': 'CS+', 'Signature': SIGNATURE, 'r': r_csplus.statistic, 'p': r_csplus.pvalue},
                                {'Analysis': 'Pearson', 'Condition': 'CS-', 'Signature': SIGNATURE, 'r': r_csminus.statistic, 'p': r_csminus.pvalue},
                                {'Analysis': 'Partial Pearson', 'Condition': 'CS+', 'Signature': SIGNATURE, 'r': r_csplus_cov['r'].iloc[0], 'p': r_csplus_cov['p-val'].iloc[0]},
                                {'Analysis': 'Partial Pearson', 'Condition': 'CS-', 'Signature': SIGNATURE, 'r': r_csminus_cov['r'].iloc[0], 'p': r_csminus_cov['p-val'].iloc[0]}])
res_correlation.to_excel(join(savedir, SIGNATURE + '_' + col_name + '_correlation_results.xlsx'))

#%% Split into upper/lower tertiles (high-risk n=57, low-risk n=57) ----------------
patexp_used['IQ'] = np.zeros(patexp_used.shape[0])
n_iq = round(patexp_used.shape[0]/3)
iq = np.quantile(patexp_used[col_name], [1/3, 2/3])

# Lower tertile
if sum(patexp_used[col_name] < iq[0]) < n_iq:
    n_add = n_iq - sum(patexp_used[col_name] < iq[0])
    selected_indices = patexp_used[col_name] < iq[0]
    selected_indices[patexp_used[patexp_used[col_name] == iq[0]].sample(n=n_add, random_state=42).index] = True
elif sum(patexp_used[col_name] < iq[0]) > n_iq:
    n_sub = sum(patexp_used[col_name] < iq[0]) - n_iq
    selected_indices = patexp_used[col_name] < iq[0]
    selected_indices[patexp_used[patexp_used[col_name] == patexp_used[patexp_used[col_name] < iq[0]][col_name].max()].sample(n=n_sub, random_state=42).index] = False
else:
    selected_indices = patexp_used[col_name] < iq[0]
patexp_used.loc[selected_indices, 'IQ'] = -1

# Upper tertile
if sum(patexp_used[col_name] > iq[1]) < n_iq:
    n_add = n_iq - sum(patexp_used[col_name] > iq[1])
    selected_indices = patexp_used[col_name] > iq[1]
    selected_indices[patexp_used[patexp_used[col_name] == iq[1]].sample(n=n_add, random_state=42).index] = True
elif sum(patexp_used[col_name] > iq[1]) > n_iq:
    n_sub = sum(patexp_used[col_name] > iq[1]) - n_iq
    selected_indices = patexp_used[col_name] > iq[1]
    selected_indices[patexp_used[patexp_used[col_name] == patexp_used[patexp_used[col_name] > iq[1]][col_name].min()].sample(n=n_sub, random_state=42).index] = False
else:
    selected_indices = patexp_used[col_name] > iq[1]
patexp_used.loc[selected_indices, 'IQ'] = 1

patexp_used = patexp_used.drop(patexp_used[patexp_used['IQ'] == 0].index)
patexp_used['IQ_label'] = patexp_used['IQ'].map({-1: 'Low tertile', 1: 'High tertile'})

print('Low-risk tertile: n = ' + str(sum(patexp_used.IQ == -1)) + '; High-risk tertile: n = ' + str(sum(patexp_used.IQ == 1)))

#%% PC1 by tertile group (sanity-check plot) ---------------------------------------
summary = patexp_used.groupby('IQ_label')[col_name].agg(['mean', 'std', 'count'])
summary['sem'] = summary['std'] / np.sqrt(summary['count'])
summary = summary.reindex(['Low tertile', 'High tertile'])

plt.figure(figsize=(5, 4))
plt.bar(summary.index, summary['mean'], yerr=summary['sem'], color=["#2B6CB0", "#E76F51"],
        capsize=8, edgecolor='black', alpha=0.8)
plt.ylabel('Mean PC1', fontsize=18)
plt.xlabel('Group', fontsize=18)
plt.title('PC1 by tertile group', fontsize=19)
plt.xticks(fontsize=17)
plt.yticks(fontsize=17)
plt.tight_layout()
plt.show()

#%% Group differences in VITCS pattern expression (CS+, CS-) between tertiles ------
rows = []
for pe in pat_exp_col:
    low = patexp_used[patexp_used['IQ_label'] == 'Low tertile'][pe].dropna()
    high = patexp_used[patexp_used['IQ_label'] == 'High tertile'][pe].dropna()

    # T-test
    stat, p = ttest_ind(high, low, equal_var=False)
    d = pg.compute_effsize(high, low, eftype='cohen')
    
    # Adjusted model (age and sex)
    model = smf.ols(f'Q("{pe}") ~ C(IQ_label) + Age_A + C(Sex)', data=patexp_used).fit()
    term = 'C(IQ_label)[T.High tertile]'
    diff = model.params[term]
    ci_lo, ci_hi = model.conf_int().loc[term]
    t_adj, p_adj = model.tvalues[term], model.pvalues[term]
    d_adj = diff / np.sqrt(model.mse_resid)
    
    anova = sm.stats.anova_lm(model, typ=2)
    F = anova.loc['C(IQ_label)', 'F']
    ss = anova.loc['C(IQ_label)', 'sum_sq']
    eta_p2 = ss / (ss + anova.loc['Residual', 'sum_sq'])
    assert np.isclose(F, t_adj**2)                       # one df: F = t^2
        
    # Adjusted means (covariates averaged over the whole sample)
    design = model.model.data.design_info
    def adj_mean(g):
        tmp = patexp_used[[pe, 'IQ_label', 'Age_A', 'Sex']].dropna().copy(); tmp['IQ_label'] = g
        X = np.asarray(patsy.build_design_matrices([design], tmp)[0]).mean(axis=0)
        r = model.t_test(X); ci = r.conf_int()[0]
        return float(r.effect), ci[0], ci[1]
    m_low, m_high = adj_mean('Low tertile'), adj_mean('High tertile')

    print(f'\n{pe}  (n high = {len(high)}, n low = {len(low)})')
    print(f'Unadjusted: t = {stat:.3f}, p = {p:.4f}, d = {d:.3f}')
    print(f'Adjusted (age, sex): F(1, {int(model.df_resid)}) = {F:.3f}, p = {p_adj:.4f}, partial eta2 = {eta_p2:.3f}')
    print(f'Adjusted difference (High - Low) = {diff:.3f}, 95% CI [{ci_lo:.3f}, {ci_hi:.3f}], d_adj = {d_adj:.3f}')
    print(f'Adjusted means: Low = {m_low[0]:.3f} [{m_low[1]:.3f}, {m_low[2]:.3f}], '
          f'High = {m_high[0]:.3f} [{m_high[1]:.3f}, {m_high[2]:.3f}]')

    rows.append({'beta_map': pe, 't_unadj': stat, 'p_unadj': p, 'd_unadj': d,
                 'F': F, 'df_resid': int(model.df_resid), 'p_adj': p_adj, 'partial_eta2': eta_p2,
                 'adj_diff_High_minus_Low': diff, 'CI_low': ci_lo, 'CI_high': ci_hi, 'd_adj': d_adj,
                 'adj_mean_Low': m_low[0], 'adj_mean_High': m_high[0]})

    summary = patexp_used.groupby('IQ_label')[pe].agg(['mean', 'std', 'count'])
    summary['sem'] = summary['std'] / np.sqrt(summary['count'])
    summary = summary.reindex(['Low tertile', 'High tertile'])

    plt.figure(figsize=(2.6, 2))
    plt.bar(summary.index, summary['mean'], yerr=summary['sem'], color=["#2B6CB0", "#E76F51"],
            capsize=8, edgecolor='black', alpha=0.8)
    x1, x2 = 0, 1
    y = (summary['mean'].max() + summary['sem'].max()) * 1.03
    h = y * 0.1
    plt.plot([x1, x1, x2, x2], [y, y + h, y + h, y], lw=1.5, c='k')
    if p <= 0.001: text = "***"
    elif p <= 0.01: text = "**"
    elif p <= 0.05: text = "*"
    elif p <= 0.1: text = "p=" + str(round(p, 2))
    else: text = "ns"
    plt.text((x1 + x2) * 0.5, (y + h) * 1.05, text, ha='center', fontsize=9)
    plt.ylim(top=(y + h) * 1.25)
    plt.ylabel(f'Mean {pe}', fontsize=13)
    plt.xticks([0, 1], ["Low\ntertile", "High\ntertile"], fontsize=12)
    plt.yticks(fontsize=12)
    plt.tight_layout()
    plt.show()

res_tertils = pd.DataFrame(rows)
res_tertils.to_excel(join(savedir, SIGNATURE + '_' + col_name + '_tertils_results.xlsx'))
patexp_used.to_excel(join(savedir, col_name + '_patexp_tertils.xlsx'))
