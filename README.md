# VITCS: Visually Induced Threat Conditioning Signature

Analysis code accompanying the manuscript *A generalizable brain signature of conditioned threat expression in humans and its relationship with anxiety*

This repository contains the MATLAB and Python code used to train, validate, and characterize **VITCS**, a whole-brain SVM-based predictive signature of threat conditioning, and to reproduce the analyses reported in the main text and Supplementary Information.

---

## Contents

```
.
├── data/              brainmask.nii, Training/Test split and 10-fold CV assignments
├── predictive_maps/   unthresholded VITCS, VITCS-early and VITCS-late weight maps
├── scripts/
│   ├── s01_ ... s10_      analysis pipeline
│   ├── fig*/figsup*       figure scripts
│   ├── utils/             shared MATLAB functions and FSL shell scripts
│   └── barplot_columns_modified_MODIFICATION.md
└── requirements.txt
```

`results/` and `figures/` are created by the scripts and are not tracked.
`predictive_maps/` contains the final VITCS, VITCS-early and VITCS-late weight maps, for users who want to apply them to their own data. They are not needed to run the pipeline, which regenerates them in `results/`.

Scripts prefixed `sNN_` are the main analysis pipeline, run in numerical order. Scripts prefixed `fig`/`figsup` reproduce the figure panels and can be run in any order, after the corresponding `sNN_` analysis; they write their output images to `figures/`. Scripts prefixed `run_` (in `scripts/utils/`) are shared subroutines called by more than one `sNN_` script (e.g. the same training/validation/bootstrap routine is reused for the main VITCS model and for the VITCS-early / VITCS-late variants).

`data/` contains the fixed inputs the pipeline reads as a starting point (brain mask, Training/Test split, 10-fold CV assignments) - as opposed to `results/`, which holds everything the scripts *generate*. See "Notes on reproducibility" below for what's included here and why.

**A note on `barplot_columns_modified.m`:** `fig02c_test_set_barplot.m` depends on a locally modified copy of CANlab's `barplot_columns.m`, meant to live alongside the original inside your CANlab Core Tools installation. To avoid redistributing a derivative of third-party licensed code, this
modified file is **not included** here. `scripts/barplot_columns_modified_MODIFICATION.md` gives exact, step-by-step instructions so you can recreate it yourself before running `fig02c_test_set_barplot.m`.

---

## Requirements

**MATLAB** (developed and tested on R2024a, macOS)
- Statistics and Machine Learning Toolbox
- Bioinformatics Toolbox (`mafdr`; `crossvalind`, only when drawing new CV folds)
- [SPM12](https://www.fil.ion.ucl.ac.uk/spm/software/spm12/) (image reading/writing, required by CanlabCore)
- [CANlab Core Tools](https://github.com/canlab/CanlabCore)
- [CANlab Neuroimaging_Pattern_Masks](https://github.com/canlab/Neuroimaging_Pattern_Masks)
- [CANlab Mediation Toolbox](https://github.com/canlab/MediationToolbox)
- Spider Toolbox (SVM backend used by CANlab's `predict`)

**Python** (developed with Python 3.13.9, macOS)
- `pandas`, `numpy`, `scipy`, `scikit-learn`, `statsmodels`, `patsy`, `pingouin`, `matplotlib`, `seaborn`, `wordcloud`, `openpyxl`

**R** (ENIGMA meta-regressions, `s05_3_ENIGMA_metaregression.R`)
- `metafor`, `dplyr`, `readxl`

**Other tools** (figure generation only)
- [FSL 6.0.7.18](https://fsl.fmrib.ox.ac.uk/) (`fslmaths`, `fslstats`, `cluster`) for the `*_PREPROC.sh` scripts and `scripts/utils/` shell functions
- [MRIcroGL 15.7.4](https://www.nitrc.org/projects/mricrogl) for the `*_mricrogl.py` brain-rendering scripts

**Hardware**
No non-standard hardware is required; all analyses were run on a standard desktop/laptop computer (no GPU needed).

---

## Installation

1. **Clone this repository.**
   ```bash
   git clone https://github.com/neuroPENlab/VITCS.git
   cd VITCS
   ```

2. **Set up MATLAB dependencies.** Install the following and add them to your MATLAB path (`addpath(genpath(...))`), in addition to this repository's own `scripts/utils/` folder (already added at the top of each `sNN_` script):
   - [CANlab Core Tools](https://github.com/canlab/CanlabCore)
   - [CANlab Mediation Toolbox](https://github.com/canlab/MediationToolbox)
   - Spider Toolbox
   
   No `mex`/compilation step is required for any of the above; adding them to the path is sufficient.

3. **Set up the Python environment.** A `requirements.txt` is provided:
   ```bash
   python3 -m venv vitcs_env
   source vitcs_env/bin/activate      # Windows: vitcs_env\Scripts\activate
   pip install -r requirements.txt
   ```

4. **Optional, figure-generation only:** install [FSL](https://fsl.fmrib.ox.ac.uk/fsl/docs/#/install/index) and [MRIcroGL](https://www.nitrc.org/projects/mricrogl) following their own installation instructions. These are only needed for the `fig*`/`figsup*` scripts, not for the main `sNN_` analysis pipeline.

5. **Edit the path placeholders.** Every script has one or more `<PATH_TO_...>` variables near the top, marked `% <-- EDIT THIS` (MATLAB) or `# <-- EDIT THIS` (Python). These must point to your local copies of the data described below before running anything (see "Data").

**Typical install time:** ~15–20 minutes on a standard desktop/laptop, excluding the time to install the third-party toolboxes/tools in steps 2 and 4 (which depend on whether they are already available on your system).

---

## Data

Raw imaging data and individual-level questionnaire data are **not included** in this repository. All scripts expect a `<PATH_TO_...>` placeholder (marked `% <-- EDIT THIS` / `# <-- EDIT THIS`) to be filled in with local paths before running, pointing to:

- first-level contrast images (CS+/CS-, newCS+/newCS-, early/late variants), organized as `<contrastdir>/<subject>/REVERSAL/FIRST_LEVEL_REVERSAL_Half_ALL/`
- questionnaire data (STAI-T, SPSRQ-P) per participant
- skin conductance response (SCR) and subjective rating tables
- restricted ENIGMA-Anxiety FC Group participant-level data (multi-site consortium data, not publicly shareable)
- Monetary Incentive Delay (MID) task contrast images (N=39; `s06_boundary_conditions_FC.m`) - restricted, not publicly shareable
- precomputed HCP-YA VITCS pattern-expression scores (`s06_boundary_conditions_FC.m`), provided by the HCP-YA collaborators (T. Wager)
- study data used in the boundary-condition analyses (SUITAS, Reddan, Baas; `s06_boundary_conditions_*.m`)
- comparison signature weight maps (Liu-SUITAS, Wen-BeyondThreat, Wager-NPS) not bundled with CANlab

**External inputs not generated by any script in this repository:**
- Neurosynth anatomical/functional term decoding (`figsup04_neurosynth_wordcloud.py`) - produced manually via [neurosynth.org](https://neurosynth.org); see Supplementary Text, "Extraction of anatomical and functional terms using NeuroSynth"
- univariate contrast maps used for comparison in `figsup08_VITCS_vs_univariate_mricrogl.py` - downloaded from a previously published study (DOI: *10.1038/s41467-025-63078-x*)

To reproduce the published Training/Test split without access to the raw data, `data/training_data.mat` and `data/test_data.mat` (the exact partition used in the manuscript, `n = 138` / `n = 34`) are provided in this repository — see `s01_train_test_split.m`, `USE_PUBLISHED_SPLIT`.

---

## Pipeline overview

Run in this order (after editing the path placeholders in each script):

| Step | Script | What it does |
|---|---|---|
| 1 | `s01_train_test_split.m` | Stratified 80/20 Training/Test split (by STAI-T) |
| 2 | `s02_train_VITCS_signature.m` | Train VITCS with 10-fold CV; SVM-C sensitivity analysis |
| 3 | `s03_1_validation_VITCS_test_set.m` | Validate VITCS on the held-out Test Set |
| 4 | `s03_2_full_sample_xval_pattern_expression.m` | Out-of-fold pattern expression, full sample (N=172) |
| 5 | `s03_3_ICC_early_late.py` | Correlation and ICC between early and late expression |
| 6 | `s04_VITCS_paired_bootstrap_encoding.m` | Paired bootstrap of weights and Haufe encoding map |
| 7 | `s05_1_generalization_ENIGMA.m`, `s05_2_generalization_ENIGMA_analysis.py`, `s05_3_ENIGMA_metaregression.R` | ENIGMA-Anxiety generalization and meta-regressions |
| 8 | `s06_boundary_conditions_FC.m`, `s06_boundary_conditions_corr.m` | Boundary conditions |
| 9 | `s07_mediation_analysis.m` | SCR mediation of subjective arousal/valence |
| 10 | `s08_anxiety_analysis.py` | Anxiety-risk analyses |
| 11 | `s09_1_comparison_existing_signatures.m` | Benchmark against published signatures |
| 12 | `s09_2_ENIGMA_signature_comparison.py`, `s09_4_anxiety_signature_comparison.py` | Paired comparisons between signatures |
| 13 | `s09_3_boundary_conditions_Holmcorr.m` | Boundary conditions Holm correction within-signature and between-signatures |
| 14 | `s10_1_VITCSearly_signature.m`, `s10_2_VITCSlate_signature.m` | Train/validate the early and late variants |

File numbers group related analyses; follow the step order above.

### Re-running the signature-parametrized scripts

`s05_1`, `s05_2`, `s07_mediation_analysis.m` and `s08_anxiety_analysis.py` take a `SIGNATURE` variable and must be re-run for each of `'VITCS'`, `'Reddan-Threat'`, `'Liu-SUITAS'` (after step 8), `'VITCS_early'` and `'VITCS_late'` (after step 6). `s05_3_ENIGMA_metaregression.R` accepts `"VITCS"`, `"Reddan-Threat"` and `"Liu-SUITAS"`.

### Figures

All figure scripts below live in `scripts/` alongside the analysis pipeline (see "Contents"); they write their output images to `figures/`.

| Script | Figure |
|---|---|
| `fig02a_1_stability_map_VITCS_PREPROC.sh`, `fig02a_2_stability_map_VITCS_mricrogl.py` | Fig. 2a, VITCS stability map |
| `fig02b_test_set_roc_plot.m` | Fig. 2b, ROC curves |
| `fig02c_test_set_barplot.m` | Fig. 2c, CS+ vs. CS- pattern expression |
| `fig05_existing_signatures_accuracy.m` | Fig. 5, accuracy across signatures |
| `figsup03a_1_encoding_map_VITCS_PREPROC.sh`, `figsup03a_2_encoding_map_VITCS_mricrogl.py` | Supp. Fig. 3a, encoding map |
| `figsup04_neurosynth_wordcloud.py` | Supp. Fig. 4, Neurosynth word clouds |
| `figsup08_VITCS_vs_univariate_mricrogl.py` | Supp. Fig. 8, VITCS vs. univariate maps |
| `figsup09a_*`, `figsup09d_*` | Supp. Fig. 9, VITCS-early / VITCS-late stability maps |

Figure scripts assume the corresponding `sNN_` analysis has already been run and expect `results/` to be populated; brain-rendering scripts (`*_mricrogl.py`) must be run from within MRIcroGL, not as standalone Python scripts.

---

## Notes on reproducibility

- The Training/Test split and the 10-fold CV assignment are controlled via saved `.mat` files provided in this repository (`data/training_data.mat`, `data/test_data.mat`, and one `data/10fold_CV_<model>.mat` per model - VITCS, VITCS-early, VITCS-late), so re-running the pipeline reproduces the exact published Training/Test partition and cross-validation folds. Set `USE_PUBLISHED_SPLIT = false` / `'new_10fold_CV', true` only if you intend to draw a fresh split (this will not reproduce the manuscript's numbers, since the original random seed was not recorded).
- The paired bootstrap (`scripts/utils/run_paired_bootstrap_encoding.m`, 5,000 resamples) and the permutation tests use fixed random seeds.
- `s09_1_comparison_existing_signatures.m` requires several third-party signature weight maps not distributed with CANlab (Liu-SUITAS, Wen-BeyondThreat, Wager-NPS); paths must be obtained from their original authors.

---
