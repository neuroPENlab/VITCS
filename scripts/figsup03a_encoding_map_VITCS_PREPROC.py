import gl
from os.path import join

# IMPORTANT: before running this script, run figsup03a_1_encoding_map_VITCS_PREPROC.sh
# RUN THIS SCRIPT IN MRIcroGL

basedir = '<PATH_TO_PROJECT>' # <-- EDIT THIS
outputdir = join(basedir, 'results', 'VITCS_development', 'stability_encoding_maps')
figdir = join(basedir, 'figures')

gl.resetdefaults()
gl.loadimage('spm152')
gl.backcolor(255, 255, 255)

# Encoding Haufe POSITIVE
gl.overlayload(join(outputdir, 'VITCS_encoding_haufe_fdr05_pos.nii.gz'))
gl.colorname(1, "8redyell")
#gl.minmax(1, 0, 1.5)
gl.opacity(1, 90)

# Encoding Haufe NEGATIVE
gl.overlayload(join(outputdir, 'VITCS_encoding_haufe_fdr05_neg_abs.nii.gz'))
gl.colorname(2, "electric_blue")
#gl.minmax(2, 0, 1)
gl.opacity(2, 90)

gl.colorbarposition(0)

gl.mosaic("A H 0.05 V 0.05 60 37 32.2 27 18 0 -6 -21; C H 0.05 V 0.05 -2.3 -29.6")

gl.savebmp(join(figdir, 'sup_fig3a_VITCS_encoding.png'))