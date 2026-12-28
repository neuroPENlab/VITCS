import gl
from os.path import join

# IMPORTANT: before running this script, run figsup09a_1_stability_map_VITCS_early_PREPROC.sh
# RUN THIS SCRIPT IN MRIcroGL

basedir = '<PATH_TO_PROJECT>' # <-- EDIT THIS
outputdir = join(basedir, 'results', 'VITCS_early_results', 'stability_encoding_maps')
figdir = join(basedir, 'figures')

gl.resetdefaults()
gl.loadimage('spm152')
gl.backcolor(255, 255, 255)

# UNC 0.01 POSITIVE
gl.overlayload(join(outputdir, 'UNC01_prunedfdr05_pos.nii.gz'))
gl.colorname(1,"8redyell")
gl.minmax(1, 0.9, 2)

# UNC 0.01 NEGATIVE
gl.overlayload(join(outputdir, 'UNC01_prunedfdr05_neg.nii.gz'))
gl.colorname(2,"electric_blue")
gl.minmax(2, 0.8, 2)

# FDR 0.05 POSITIVE
gl.overlayload(join(outputdir, 'VITCS-early_pairedboot_weights_fdr05_pos_bin.nii.gz'))
gl.colorname(3,"8redyell")
gl.minmax(3, 0, 1)

# FDR 0.05 NEGATIVE
gl.overlayload(join(outputdir, 'VITCS-early_pairedboot_weights_fdr05_neg_bin.nii.gz'))
gl.colorname(4,"electric_blue")
gl.minmax(4, 0, 1.3)

gl.colorbarposition(0)

gl.mosaic("A H 0.08 V 0.08 52 39 22 17 -9 S H 0.08 V 0.08 -44 -35 -9.5 C H 0.08 V 0.08 48 -28 -62")

gl.savebmp(join(figdir, 'sup_fig9a_VITCS_early.png'))