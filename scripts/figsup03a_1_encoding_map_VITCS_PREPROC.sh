#!/usr/bin/env bash

basedir="<PATH_TO_PROJECT>" # <-- EDIT THIS
scritsdir="${basedir}/scripts/utils"
outputdir="${basedir}/results/VITCS_development/stability_encoding_maps"

# (1) Separate positive and negative clusters and binarize
bash ${scritsdir}/process_stability_map.sh  "${outputdir}/VITCS_encoding_haufe_fdr05.nii" \
												"${outputdir}/VITCS_encoding_haufe_fdr05_pos_bin.nii.gz" \
 												"${outputdir}/VITCS_encoding_haufe_fdr05_neg_bin.nii.gz"

# (2) Multiply binerized maps to the original map
fslmaths "${outputdir}/VITCS_encoding_haufe_fdr05.nii" -mul "${outputdir}/VITCS_encoding_haufe_fdr05_pos_bin.nii.gz" \
												"${outputdir}/VITCS_encoding_haufe_fdr05_pos.nii.gz"

fslmaths "${outputdir}/VITCS_encoding_haufe_fdr05.nii" -mul -abs "${outputdir}/VITCS_encoding_haufe_fdr05_neg_bin.nii.gz" \
												"${outputdir}/VITCS_encoding_haufe_fdr05_neg_abs.nii.gz"