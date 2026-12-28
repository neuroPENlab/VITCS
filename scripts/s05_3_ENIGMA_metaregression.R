# =====================================================================
# s05_3_ENIGMA_metaregression.R
#
# Between-dataset heterogeneity across the ENIGMA-Anxiety FC datasets:
#   1. Pooled accuracy and heterogeneity (all signatures)
#   2. Leave-one-dataset-out sensitivity analysis (VITCS)
#   3. Meta-regressions, one moderator at a time (VITCS)
#   4. US type adjusted for clinical status and CS type (VITCS)
#
# Run once per signature: set SIGNATURE below and re-run.
# Input: ENIGMA_<SIGNATURE>_accuracy_bydataset.xlsx, one row per dataset
#        (from s05_2_generalization_ENIGMA_analysis.py)
# =====================================================================
# install.packages(c("metafor", "dplyr", "readxl"))
library(metafor)
library(dplyr)
library(readxl)

# --- User settings (TO EDIT) -----------------------------------------
dir_treb  <- "<PATH_TO_PROJECT>"         # EDIT THIS

SIGNATURE <- "VITCS"   # "VITCS" | "Reddan-Threat" | "Liu-SUITAS"
save_dir <- file.path(dir_treb, "results",
                      if (SIGNATURE == "VITCS") "VITCS_ENIGMA_generalization"
                      else "comparison_existing_signatures")
excel <- file.path(save_dir, paste0("ENIGMA_", SIGNATURE, "_accuracy_bydataset.xlsx"))

save_csv <- function(x, name) {
  write.csv(x, file.path(save_dir, paste0(SIGNATURE, "_", name, ".csv")), row.names = FALSE)
}

# --- Data ------------------------------------------------------------
dat <- as.data.frame(read_excel(excel))
stopifnot(nrow(dat) == 25, sum(dat$n) == 1751)
dat <- dat %>% mutate(
  us_shock   = factor(as.integer(US_type == "electric_shock"), levels = 0:1,
                      labels = c("non-shock", "shock")),
  clinical   = factor(as.integer(diagnosis != "healthy"), levels = 0:1,
                      labels = c("healthy only", "includes patients")),
  cs_type    = factor(as.integer(CS_type == "neutral pictures"), levels = 0:1,
                      labels = c("other", "neutral pictures")),
  p_us10     = pair_rate / 10,           # per 10-point increase in reinforcement rate
  pct_female = n_female / n * 100
)

# Logit proportion of correctly classified participants (yi) and variance (vi).
# escalc adds 1/2 only to datasets at 0% or 100%.
dat <- escalc(measure = "PLO", xi = k, ni = n, data = dat, slab = paste("Dataset", dataset))

# --- 1. Random-effects model: pooled accuracy and heterogeneity -----
res0 <- rma(yi, vi, data = dat, method = "REML", test = "knha")
print(res0)
pooled <- predict(res0, transf = transf.ilogit) # pooled accuracy; pi.lb / pi.ub = 95% PREDICTION interval (new dataset)
print(pooled)

save_csv(data.frame(signature = SIGNATURE, k_datasets = res0$k, accuracy = pooled$pred,
                    ci_lb = pooled$ci.lb, ci_ub = pooled$ci.ub, pi_lb = pooled$pi.lb, pi_ub = pooled$pi.ub,
                    tau = sqrt(res0$tau2), I2 = res0$I2, Q = res0$QE, Q_df = res0$k - res0$p, Q_p = res0$QEp),
         file.path(save_dir, paste0(SIGNATURE, "_heterogeneity.csv")), row.names = FALSE)


p <- predict(res0, transf = transf.ilogit)

# Sections 2-4 are reported for VITCS only
if (SIGNATURE == "VITCS") {
  # --- 2. Leave-one-dataset-out --------------------------------------
  loo <- as.data.frame(leave1out(res0, transf = transf.ilogit))
  print(loo)
  print(range(loo$estimate))
  print(range(loo$I2))
  save_csv(cbind(excluded = dat$dataset, loo), "leave_one_out")

  # --- 3. Single-moderator meta-regressions (exploratory) ------------
  mods_list <- list(US = ~ us_shock, reinforcement = ~ p_us10, clinical = ~ clinical,
                    CS = ~ cs_type, age = ~ age_mean, female = ~ pct_female)
  
  fits <- lapply(mods_list, function(f) {
    rma(yi, vi, mods = f, data = dat, method = "REML", test = "knha")
  })
  
  moderators <- bind_rows(lapply(names(fits), function(nm) {
    m <- fits[[nm]]
    data.frame(moderator = nm, k_datasets = m$k, OR = exp(as.numeric(m$beta[2])),
               OR_lb = exp(m$ci.lb[2]), OR_ub = exp(m$ci.ub[2]), p = m$pval[2], R2 = m$R2, residual_I2 = m$I2)}))
  print(moderators)
  save_csv(moderators, file.path(save_dir, paste0(SIGNATURE, "_metaregression_single.csv")))
  
  # US type: permutation p-value (only 5 non-shock datasets)
  set.seed(2026)
  perm_US <- permutest(fits$US, iter = 5000)
  print(perm_US)
  
  # Model-estimated accuracy, non-shock (0) vs shock (1)
  pred_US <- predict(fits$US, newmods = c(0, 1), transf = transf.ilogit)
  print(pred_US)
  save_csv(data.frame(US = c("non-shock", "shock"), accuracy = pred_US$pred, ci_lb = pred_US$ci.lb, ci_ub = pred_US$ci.ub,
                      permutation_p = perm_US$pval[2]),  file.path(save_dir, paste0(SIGNATURE, "_metaregression_US_accuracy.csv")))
  
  # --- 4. US type adjusted for clinical status and CS type -----------
  res_joint <- rma(yi, vi, mods = ~ us_shock + clinical + cs_type, data = dat, method = "REML", test = "knha")
  print(res_joint)
  
  save_csv(data.frame(term = rownames(res_joint$beta), OR = exp(as.numeric(res_joint$beta)),
                      OR_lb = exp(res_joint$ci.lb), OR_ub = exp(res_joint$ci.ub), p = res_joint$pval),
           file.path(save_dir, paste0(SIGNATURE, "_metaregression_joint.csv")))
}
