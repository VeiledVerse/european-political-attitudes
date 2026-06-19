# =============================================================================
# REPORT 1 - SUPERVISED LEARNING
# Predicting Immigration Restrictionism in Europe
# ESS Round 11 (ESS11e04_1.csv)
# Statistical Learning | Prof. Silvia Salini | University of Milan
# =============================================================================

# ── STEP 1: Environment Setup ─────────────────────────────────────────────────

# Install required packages (run once for reproducibility, then comment out)
# install.packages(c("tidyverse", "caret", "randomForest", "gbm", "MASS", "pROC"))

library(tidyverse)     # data wrangling (also loads ggplot2)
library(caret)         # train/test split, cross-validation
library(randomForest)  # Model 3: Random Forest
library(gbm)           # Model 4: Gradient Boosting
library(MASS)          # Model 2: LDA
library(pROC)          # ROC curves and AUC

# Resolve conflict: randomForest overrides ggplot2's margin
margin <- ggplot2::margin

# Set working directory to project root (adjust path if needed, or open via .Rproj)
setwd("d:/University/Master's Degree/University of Milan/1st Year/Machine Learning & Statistical Learning/Statistical Learning Module/Project")

# Prevent Rplots.pdf creation in non-interactive sessions
pdf(NULL)

# Load the dataset
ess_raw_50k <- read.csv("Dataset/ESS11e04_1.csv")

# Confirm load
cat("Raw Dimensions:", dim(ess_raw_50k), "\n")          # Expect 50116 rows × 691 columns
cat("Number of Countries:", length(unique(ess_raw_50k$cntry)), "\n")   # Expect 30


# ── STEP 2: Variable Selection ────────────────────────────────────────────────

# Variable group
target_vars     <- c("imsmetn", "imdfetn", "impcntr")
robustness_vars <- c("imbgeco", "imueclt", "imwbcnt")
predictor_vars  <- c(
  "cntry",                              # Country (key structural predictor - 30 levels)
  "gndr", "agea", "eisced", "domicil",  # Demographics
  "hincfel", "pdwrk", "uempla",         # Economic position
  "lrscale", "polintr", "gincdif",      # Political values
  "trstplt", "trstprl", "stfgov",       # Institutional trust
  "euftf",                              # EU attachment
  "ppltrst", "pplfair",                 # Social trust
  "rlgblg", "rlgatnd",                  # Religion
  "brncntr",                            # Migration background (born in country)
  "netusoft"                            # Internet use frequency
)

# Subset to needed columns only
df <- ess_raw_50k[, c(predictor_vars, target_vars, robustness_vars)]
cat("\nSubset dimensions:", dim(df), "\n")


# ── STEP 2 (cont.): Per-Variable NA Replacement ───────────────────────────────
#
# ESS uses different missing codes depending on the variable's scale.
# We NEVER apply a generic recode - we go variable by variable.
#
# Classes of special codes in ESS R11:
#   Scale 0–10  → Refusal=77, Don't know=88, No answer=99
#   Scale 1–4/5/7 → Refusal=7, Don't know=8, No answer=9
#   agea        → Not available=999 (no refusal/don't know)
#   gndr        → No answer=9 (no refusal/don't know)
#   eisced      → Refusal=77, Don't know=88, No answer=99  (55=Other → treat as NA)
#   pdwrk/uempla → binary 0/1 - no special codes apply

# Group 1 - special codes are 77, 88, 99 → replace with NA
# Includes all 0–10 scale variables
codes_77_88_99 <- c("lrscale", "trstplt", "trstprl", "stfgov", "euftf",
                    "ppltrst", "pplfair",
                    "imbgeco", "imueclt", "imwbcnt",  # robustness items, also 0-10
                    "rlgatnd")                         # 1-7 scale, same special codes

df[codes_77_88_99] <- lapply(df[codes_77_88_99], function(x) {
  x[x %in% c(77, 88, 99)] <- NA
  x
})

# Group 2 - special codes are 7, 8, 9 → replace with NA
# All short-scale (1–4 or 1–5) ordinal and binary variables
codes_7_8_9 <- c("imsmetn", "imdfetn", "impcntr",  # 1–4: target items
                 "hincfel",                          # 1–4: income feeling
                 "domicil",                          # 1–5: urban/rural
                 "polintr",                          # 1–4: political interest
                 "gincdif",                          # 1–5: govt reduce inequality
                 "rlgblg",                           # 1–2: belongs to religion
                 "netusoft",                         # 1–5: internet use
                 "brncntr")                          # 1–2: born in country

df[codes_7_8_9] <- lapply(df[codes_7_8_9], function(x) {
  x[x %in% c(7, 8, 9)] <- NA
  x
})

# Group 3 - Standalone variables with their own code structures
df$agea[df$agea == 999]                      <- NA  # calculated var; 999 = not available
df$gndr[df$gndr == 9]                        <- NA  # 9 = no answer (no refusal code)
df$eisced[df$eisced %in% c(0, 55, 77, 88, 99)] <- NA  # 0=unclassifiable, 55=other, 77/88/99 standard

# pdwrk, uempla: binary 0/1 - no special codes to remove


# ── STEP 2 (cont.): Valid Range Enforcement ──────────────────────────────────
#
# Belt-and-suspenders check: zero out anything still outside the documented valid range.
# This catches any edge cases not handled by the code removal above.

valid_ranges <- list(
  imsmetn  = c(1, 4),
  imdfetn  = c(1, 4),
  impcntr  = c(1, 4),
  imbgeco  = c(0, 10),
  imueclt  = c(0, 10),
  imwbcnt  = c(0, 10),
  gndr     = c(1, 2),
  agea     = c(15, 110),
  eisced   = c(1, 7),   # 1–7 = education levels; 0 already set to NA above
  domicil  = c(1, 5),
  hincfel  = c(1, 4),
  pdwrk    = c(0, 1),
  uempla   = c(0, 1),
  lrscale  = c(0, 10),
  polintr  = c(1, 4),
  gincdif  = c(1, 5),
  trstplt  = c(0, 10),
  trstprl  = c(0, 10),
  stfgov   = c(0, 10),
  euftf    = c(0, 10),
  ppltrst  = c(0, 10),
  pplfair  = c(0, 10),
  rlgblg   = c(1, 2),
  rlgatnd  = c(1, 7),
  brncntr  = c(1, 2),
  netusoft = c(1, 5)
)

for (var in names(valid_ranges)) {
  if (var %in% names(df)) {
    lo <- valid_ranges[[var]][1]
    hi <- valid_ranges[[var]][2]
    df[[var]][df[[var]] < lo | df[[var]] > hi] <- NA
  }
}


# ── STEP 2 (cont.): Build the Target Variable ────────────────────────────────

# Average the three primary restrictionism items (1=many allowed, 4=none allowed)
# Higher score = more restrictive/hostile
df$restrictionism_composite_score <- rowMeans(df[, target_vars], na.rm = FALSE)

# Binary target: above median = restrictionist (1), at/below = permissive (0)
median_restrictionism_cutoff <- median(df$restrictionism_composite_score, na.rm = TRUE)
df$restrictionist <- ifelse(df$restrictionism_composite_score > median_restrictionism_cutoff, 1, 0)
df$restrictionist <- as.factor(df$restrictionist)

cat("\n── Target variable ──\n")
cat("Median threshold:", median_restrictionism_cutoff, "\n")
print(table(df$restrictionist, useNA = "always"))
cat("Class proportions (%):", round(prop.table(table(df$restrictionist)) * 100, 1), "\n")


# ── STEP 2 (cont.): Drop NAs and Finalise Modelling Dataset ──────────────────

# Build modelling dataframe: predictors + binary target (robustness items kept separate)
model_vars <- c(predictor_vars, "restrictionist")
df_model   <- df[, model_vars]
df_model   <- na.omit(df_model)

cat("\n── After dropping NAs ──\n")
cat("Rows remaining:", nrow(df_model), "\n")
cat("Class split:\n")
print(table(df_model$restrictionist))
cat("Class proportions (%):", round(prop.table(table(df_model$restrictionist)) * 100, 1), "\n")

cat("\n── Missingness by variable (before NA drop) ──\n")
missingness <- sort(colSums(is.na(df[, model_vars])), decreasing = TRUE)
print(missingness[missingness > 0])


# ── Shared palette & theme (define ONCE here, used by all plots) ──────────────
CLR_LO <- "#74add1"   # muted blue  (low importance)
CLR_HI <- "#d73027"   # red-orange  (high importance)

theme_report <- function(base_size = 12) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.title       = element_text(face = "bold", size = base_size + 2, hjust = 0),
      plot.subtitle    = element_text(color = "grey45", size = base_size - 2,
                                      hjust = 0, margin = margin(b = 12)),
      plot.caption     = element_text(color = "grey55", size = base_size - 3,
                                      hjust = 0, margin = margin(t = 8)),
      plot.margin      = margin(20, 25, 15, 20),
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(color = "grey92", linewidth = 0.4),
      axis.text        = element_text(size = base_size - 1, color = "grey40"),
      axis.title       = element_text(size = base_size - 1),
      axis.title.x     = element_text(margin = margin(t = 8)),
      axis.title.y     = element_text(margin = margin(r = 8))
    )
}


# ── STEP 3: Exploratory Data Analysis (EDA) ──────────────────────────────────
#
# Goal: Plots that tell the story before modelling.
# All plots saved to a /Plots folder in the project root.

dir.create("Plots", showWarnings = FALSE)

# Work from df_model (complete cases only)
# Temporary numeric helper for computing group means
df_model$restrictionist_numeric <- as.numeric(as.character(df_model$restrictionist))


# ── PLOT 1: Restrictionism rate by country ────────────────────────────────────
country_restrictionism_rates <- df_model %>%
  group_by(cntry) %>%
  summarise(rate = mean(restrictionist_numeric), n = n(), .groups = "drop") %>%
  arrange(rate) %>%
  mutate(cntry = factor(cntry, levels = cntry))

p1 <- ggplot(country_restrictionism_rates, aes(x = cntry, y = rate, fill = rate)) +
  geom_col(width = 0.72) +
  geom_hline(yintercept = 0.5, linetype = "dashed", colour = "grey45", linewidth = 0.45) +
  scale_fill_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_y_continuous(
    labels = scales::percent_format(accuracy = 1),
    limits = c(0, 1),
    expand = expansion(mult = c(0, 0.04))
  ) +
  labs(
    title    = "Immigration Restrictionism Rate by Country",
    subtitle = "Share of respondents classified as restrictionist (above-median composite score)",
    x = NULL, y = "Restrictionist rate",
    caption  = "ESS Round 11 | N = 37,318 complete cases"
  ) +
  theme_report() +
  theme(
    axis.text.x        = element_text(angle = 45, hjust = 1),
    panel.grid.major.x = element_blank()
  )

ggsave("Plots/supervised_p1_country_rates.png", p1, width = 10, height = 5.5, dpi = 200, bg = "white")
print(p1)

cat("\n── Restrictionism rate by country (low to high) ──\n")
print(as.data.frame(country_restrictionism_rates[, c("cntry", "rate", "n")]), digits = 3)


# ── PLOT 2: Restrictionism rate by education level ────────────────────────────
education_restrictionism_rates <- df_model %>%
  group_by(eisced) %>%
  summarise(rate = mean(restrictionist_numeric), n = n(), .groups = "drop") %>%
  filter(!is.na(eisced))

educ_labels <- c("1" = "< Lower\nsecondary",
                 "2" = "Lower\nsecondary",
                 "3" = "Lower upper\nsecondary",
                 "4" = "Upper\nsecondary",
                 "5" = "Sub-degree\nvocational",
                 "6" = "BA level",
                 "7" = ">= MA level")

p2 <- ggplot(education_restrictionism_rates, aes(x = factor(eisced), y = rate, fill = rate)) +
  geom_col(width = 0.65) +
  geom_text(aes(label = paste0("n=", scales::comma(n))),
            vjust = -0.4, size = 3, colour = "grey45") +
  scale_fill_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_x_discrete(labels = educ_labels) +
  scale_y_continuous(
    labels = scales::percent_format(accuracy = 1),
    limits = c(0, 0.75),
    expand = expansion(mult = c(0, 0.1))
  ) +
  labs(
    title    = "Restrictionism Rate by Education Level",
    subtitle = "ES-ISCED harmonised scale - higher education consistently predicts lower restrictionism",
    x = "Education level (ES-ISCED)", y = "Restrictionist rate",
    caption  = "ESS Round 11 | N = 37,318 complete cases"
  ) +
  theme_report() +
  theme(panel.grid.major.x = element_blank())

ggsave("Plots/supervised_p2_education_rates.png", p2, width = 8, height = 5.5, dpi = 200, bg = "white")
print(p2)


# ── PLOT 3: Restrictionism rate by left-right self-placement ──────────────────
leftright_restrictionism_rates <- df_model %>%
  group_by(lrscale) %>%
  summarise(rate = mean(restrictionist_numeric), n = n(), .groups = "drop") %>%
  filter(!is.na(lrscale))

p3 <- ggplot(leftright_restrictionism_rates, aes(x = lrscale, y = rate)) +
  geom_smooth(method = "loess", se = TRUE, colour = "grey55",       # smooth behind points
              fill = "grey88", linewidth = 0.7, span = 0.75) +
  geom_point(aes(size = n, colour = rate), alpha = 0.9) +           # points on top
  scale_colour_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_x_continuous(breaks = 0:10,
                     labels = c("0\n(Left)", as.character(1:9), "10\n(Right)")) +
  scale_y_continuous(labels = scales::percent_format(accuracy = 1)) +
  scale_size_continuous(name = "N respondents", range = c(2, 9),
                        labels = scales::comma) +
  labs(
    title    = "Restrictionism Rate by Left–Right Political Self-Placement",
    subtitle = "Point size = N respondents; band = 95% CI from LOESS smooth",
    x = "Left–right scale", y = "Restrictionist rate",
    caption  = "ESS Round 11 | lrscale NA excluded (14.9% of respondents)"
  ) +
  theme_report() +
  theme(legend.position = "right")

ggsave("Plots/supervised_p3_leftright_rates.png", p3, width = 8, height = 5, dpi = 200, bg = "white")
print(p3)


# ── PLOT 4: Missingness by predictor ─────────────────────────────────────────
missingness_df <- data.frame(
  variable  = names(missingness[missingness > 0]),
  n_missing = as.integer(missingness[missingness > 0]),
  pct       = as.numeric(missingness[missingness > 0]) / nrow(df) * 100
) %>%
  filter(variable != "restrictionist") %>%
  arrange(desc(n_missing)) %>%
  mutate(variable = factor(variable, levels = rev(variable)))

p4 <- ggplot(missingness_df, aes(x = pct, y = variable, fill = pct)) +
  geom_col(width = 0.65) +
  geom_text(aes(label = paste0(round(pct, 1), "%")),
            hjust = -0.15, size = 3.2, colour = "grey35") +
  scale_fill_gradient(low = "grey75", high = "#fc8d59", guide = "none") +
  scale_x_continuous(
    expand = expansion(mult = c(0, 0.18)),   # right-side room for text labels
    labels = function(x) paste0(x, "%")
  ) +
  labs(
    title    = "Missing Data by Predictor Variable",
    subtitle = "% of all 50,116 respondents | listwise deletion applied to model dataset",
    x = "% missing", y = NULL,
    caption  = "ESS Round 11"
  ) +
  theme_report() +
  theme(panel.grid.major.y = element_blank())

ggsave("Plots/supervised_p4_missingness.png", p4, width = 7, height = 5, dpi = 200, bg = "white")
print(p4)

cat("\nEDA complete - 4 plots saved to /Plots\n")


# ── STEP 4: Encoding and Final Dataset Preparation ────────────────────────────

# Country: set Italy (IT) as reference level 
df_model$cntry <- relevel(factor(df_model$cntry), ref = "IT")

# Binary variables → factor
df_model$gndr    <- factor(df_model$gndr)    # 1=Male, 2=Female
df_model$rlgblg  <- factor(df_model$rlgblg)  # 1=Yes, 2=No
df_model$brncntr <- factor(df_model$brncntr) # 1=Born in country, 2=No
df_model$pdwrk   <- factor(df_model$pdwrk)   # 0=Not in paid work, 1=Yes
df_model$uempla  <- factor(df_model$uempla)  # 0=Not unemployed, 1=Yes

# Ordinal variables (eisced, domicil, hincfel, polintr, gincdif, rlgatnd, netusoft):
# kept as numeric - tree models handle them naturally; logistic treats as continuous
# (standard and defensible for ordered survey scales)

# Remove temporary helper column
df_model$restrictionist_numeric <- NULL

cat("\n── Encoding check ──\n")
cat("cntry reference level:", levels(df_model$cntry)[1], "\n")
cat("gndr levels:", levels(df_model$gndr), "\n")
cat("restrictionist levels:", levels(df_model$restrictionist), "\n")


# ── Train / Test Split: 80% train, 20% test ───────────────────────────────────

set.seed(77)
train_idx  <- createDataPartition(df_model$restrictionist, p = 0.80, list = FALSE)
train_data <- df_model[ train_idx, ]
test_data  <- df_model[-train_idx, ]

cat("\n── Train / Test split ──\n")
cat("Train rows:", nrow(train_data), "\n")
cat("Test rows: ", nrow(test_data),  "\n")
cat("Train class split (%):",
    round(prop.table(table(train_data$restrictionist)) * 100, 1), "\n")
cat("Test class split (%):",
    round(prop.table(table(test_data$restrictionist)) * 100, 1), "\n")


# ── STEP 5: Model 1 - Logistic Regression ────────────────────────────────────
#
# Two models: A (without country) and B (with country).
# The AUC gap between them is the central finding of Report 1.

# ── Model A: Without country ──────────────────────────────────────────────────

glm_without_country <- glm(
  restrictionist ~ gndr + agea + eisced + domicil +
    hincfel + pdwrk + uempla +
    lrscale + polintr + gincdif +
    trstplt + trstprl + stfgov +
    euftf +
    ppltrst + pplfair +
    rlgblg + rlgatnd +
    brncntr + netusoft,
  data   = train_data,
  family = binomial
)

pred_prob_without_country <- predict(glm_without_country, newdata = test_data, type = "response")
roc_logistic_without_country  <- roc(test_data$restrictionist, pred_prob_without_country, quiet = TRUE)
auc_logistic_without_country  <- as.numeric(auc(roc_logistic_without_country))

cat("\n── Model A (Logistic, no country) ──\n")
cat("AUC:", round(auc_logistic_without_country, 4), "\n")


# ── Model B: With country ─────────────────────────────────────────────────────

glm_with_country <- glm(
  restrictionist ~ .,
  data   = train_data,
  family = binomial
)

pred_prob_with_country <- predict(glm_with_country, newdata = test_data, type = "response")
roc_logistic_with_country  <- roc(test_data$restrictionist, pred_prob_with_country, quiet = TRUE)
auc_logistic_with_country  <- as.numeric(auc(roc_logistic_with_country))

cat("\n── Model B (Logistic, with country) ──\n")
cat("AUC:", round(auc_logistic_with_country, 4), "\n")
cat("AUC gain from adding country:", round(auc_logistic_with_country - auc_logistic_without_country, 4), "\n")


# ── ROC comparison plot ───────────────────────────────────────────────────────
# Extract raw TPR/FPR coordinates from pROC objects for ggplot
roc_df <- bind_rows(
  tibble(
    fpr   = 1 - roc_logistic_without_country$specificities,
    tpr   = roc_logistic_without_country$sensitivities,
    model = paste0("Without country  (AUC = ", round(auc_logistic_without_country, 3), ")")
  ),
  tibble(
    fpr   = 1 - roc_logistic_with_country$specificities,
    tpr   = roc_logistic_with_country$sensitivities,
    model = paste0("With country  (AUC = ", round(auc_logistic_with_country, 3), ")")
  )
) %>%
  mutate(model = factor(model, levels = unique(model)))  # lock legend order

p5 <- ggplot(roc_df, aes(x = fpr, y = tpr, colour = model)) +
  geom_abline(intercept = 0, slope = 1, linetype = "dashed",        # chance baseline
              colour = "grey65", linewidth = 0.5) +
  geom_line(linewidth = 1.1) +
  scale_colour_manual(values = c("#4575b4", "#d73027"), name = NULL) +
  scale_x_continuous(
    labels = scales::percent_format(accuracy = 1),
    limits = c(0, 1), expand = expansion(add = c(0.005, 0.005))
  ) +
  scale_y_continuous(
    labels = scales::percent_format(accuracy = 1),
    limits = c(0, 1), expand = expansion(add = c(0.005, 0.005))
  ) +
  labs(
    title    = "ROC Curves - Logistic Regression",
    subtitle = "Classifier comparison with and without country fixed effects",
    x        = "False Positive Rate (1 − Specificity)",
    y        = "True Positive Rate (Sensitivity)"
  ) +
  theme_report() +
  theme(
    legend.position   = c(0.72, 0.13),          # bottom-right (empty corner of ROC space)
    legend.background = element_rect(fill = "white", colour = "grey88", linewidth = 0.3),
    legend.margin     = margin(5, 10, 5, 10),
    legend.key.width  = unit(1.5, "cm")
  )

ggsave("Plots/supervised_p5_roc_logistic_comparison.png", p5,
       width = 7, height = 7, dpi = 200, bg = "white")
print(p5)


# ── Coefficient inspection for Model B ───────────────────────────────────────

coefs_logistic_with_country <- as.data.frame(summary(glm_with_country)$coefficients)
coefs_logistic_with_country$variable <- rownames(coefs_logistic_with_country)
rownames(coefs_logistic_with_country) <- NULL
coefs_logistic_with_country <- coefs_logistic_with_country[, c("variable", "Estimate", "Std. Error", "z value", "Pr(>|z|)")]

# Individual-level predictors - sorted by absolute estimate (effect size)
cat("\n── Model B: Individual-level coefficients (non-country) ──\n")
indiv_coefs_logistic_with_country <- coefs_logistic_with_country[!grepl("^cntry", coefs_logistic_with_country$variable), ]
print(indiv_coefs_logistic_with_country[order(abs(indiv_coefs_logistic_with_country$Estimate), decreasing = TRUE), ], digits = 3, row.names = FALSE)

# Country dummies - sorted high to low (most restrictive vs. Italy at top)
cat("\n── Model B: Country coefficients (reference = Italy) ──\n")
country_dummy_coefs <- coefs_logistic_with_country[grepl("^cntry", coefs_logistic_with_country$variable), ]
print(country_dummy_coefs[order(country_dummy_coefs$Estimate, decreasing = TRUE), ], digits = 3, row.names = FALSE)


# ── STEP 6: Model 2 - LDA ────────────────────────────────────────────────────
#
# Linear Discriminant Analysis assumes multivariate normality and equal covariance
# matrices across classes. Expected to underperform logistic on ordinal survey data.
# The comparison is the analytical point - not the performance itself.
#
# Note: MASS::lda() and dplyr::select() conflict - using :: notation to be explicit.

lda_model <- MASS::lda(restrictionist ~ ., data = train_data)

lda_pred  <- predict(lda_model, newdata = test_data)
prob_lda  <- lda_pred$posterior[, "1"]  # P(restrictionist = 1)
roc_lda   <- roc(test_data$restrictionist, prob_lda, quiet = TRUE)
auc_lda   <- as.numeric(auc(roc_lda))

cat("\n── Model 2 (LDA) ──\n")
cat("AUC:", round(auc_lda, 4), "\n")
cat("vs. Logistic B:", round(auc_logistic_with_country, 4),
    " | difference:", round(auc_lda - auc_logistic_with_country, 4), "\n")


# ── Running model comparison table ───────────────────────────────────────────

running_model_comparison <- data.frame(
  Model = c("Logistic (no country)", "Logistic (with country)", "LDA"),
  AUC   = round(c(auc_logistic_without_country, auc_logistic_with_country, auc_lda), 4)
)
cat("\n── Model comparison so far ──\n")
print(running_model_comparison, row.names = FALSE)


# ── STEP 7: Model 3 - Random Forest ──────────────────────────────────────────
#
# Key contribution: variable importance tells us which predictors actually matter.
# Expected: cntry will dominate, followed by lrscale and eisced.
# This is the centrepiece visualization of Report 1.

set.seed(77)
rf_model <- randomForest(
  restrictionist ~ .,
  data       = train_data,
  ntree      = 500,
  importance = TRUE   # needed for varImpPlot and importance()
)

# AUC on test set
prob_rf  <- predict(rf_model, newdata = test_data, type = "prob")[, "1"]
roc_rf   <- roc(test_data$restrictionist, prob_rf, quiet = TRUE)
auc_rf   <- as.numeric(auc(roc_rf))

cat("\n── Model 3 (Random Forest) ──\n")
cat("AUC:", round(auc_rf, 4), "\n")
print(rf_model)  # OOB error rate as a sanity check


# ── Variable importance plot ──────────────────────────────────────────────────
# Mean Decrease in Accuracy (MDA): how much AUC drops when a variable is permuted
# Mean Decrease in Gini (MDG): total decrease in node impurity from splits on that variable
# MDA is more informative for our purposes - use it as the primary importance metric

rf_variable_importance_df <- as.data.frame(importance(rf_model))
rf_variable_importance_df$variable <- rownames(rf_variable_importance_df)
rf_variable_importance_df <- rf_variable_importance_df[order(rf_variable_importance_df$MeanDecreaseAccuracy, decreasing = TRUE), ]

cat("\n── Variable importance (top 15 by Mean Decrease Accuracy) ──\n")
print(head(rf_variable_importance_df[, c("variable", "MeanDecreaseAccuracy", "MeanDecreaseGini")], 15),
      digits = 3, row.names = FALSE)


# ── p6: RF variable importance - lollipop ────────────────────────────────────
rf_plot_df <- rf_variable_importance_df %>%
  slice_head(n = 20) %>%
  mutate(variable = factor(variable, levels = rev(variable)))  # top variable at top

p6 <- ggplot(rf_plot_df, aes(x = MeanDecreaseAccuracy, y = variable)) +
  geom_segment(aes(x = 0, xend = MeanDecreaseAccuracy, y = variable, yend = variable),
               color = "grey82", linewidth = 0.7) +
  geom_point(aes(color = MeanDecreaseAccuracy), size = 4) +
  scale_color_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_x_continuous(expand = expansion(mult = c(0, 0.08))) +
  labs(
    title    = "Variable Importance - Random Forest",
    subtitle = "Mean Decrease in Accuracy (permutation-based importance)",
    x        = "Mean Decrease Accuracy",
    y        = NULL
  ) +
  theme_report()

ggsave("Plots/supervised_p6_varImportance_rf.png", p6,
       width = 8, height = 6.5, dpi = 200, bg = "white")
print(p6)



# ── STEP 8: Model 4 - Gradient Boosting (GBM) ────────────────────────────────
#
# GBM sequentially builds weak learners, each correcting the previous one.
# cv.folds = 5 selects the optimal number of trees (n.trees) automatically.
# This typically gives the best predictive performance of the four models.

set.seed(77)
gbm_model <- gbm(
  as.numeric(as.character(restrictionist)) ~ .,
  data             = train_data,
  distribution     = "bernoulli",   # binary outcome
  n.trees          = 1000,
  interaction.depth = 4,
  shrinkage        = 0.05,          # learning rate
  n.minobsinnode   = 20,
  cv.folds         = 5,
  verbose          = FALSE
)

# Find optimal number of trees via CV
gbm_optimal_tree_count <- gbm.perf(gbm_model, method = "cv", plot.it = FALSE)
cat("\n── GBM optimal trees (CV):", gbm_optimal_tree_count, "──\n")

# AUC on test set using optimal trees
prob_gbm <- predict(gbm_model, newdata = test_data,
                    n.trees = gbm_optimal_tree_count, type = "response")
roc_gbm  <- roc(test_data$restrictionist, prob_gbm, quiet = TRUE)
auc_gbm  <- as.numeric(auc(roc_gbm))

cat("AUC:", round(auc_gbm, 4), "\n")


# ── GBM variable importance ───────────────────────────────────────────────────

gbm_variable_importance_df <- summary(gbm_model, n.trees = gbm_optimal_tree_count, plotit = FALSE)
cat("\n── GBM variable importance (top 15) ──\n")
print(head(gbm_variable_importance_df, 15), digits = 3, row.names = FALSE)

# ── p7: GBM variable importance - bar ────────────────────────────────────────
gbm_plot_df <- head(gbm_variable_importance_df, 15) %>%
  mutate(var = factor(var, levels = rev(var)))  # top variable at top

p7 <- ggplot(gbm_plot_df, aes(x = rel.inf, y = var, fill = rel.inf)) +
  geom_col(width = 0.65) +
  geom_text(aes(label = sprintf("%.1f%%", rel.inf)),
            hjust = -0.15, size = 3.2, color = "grey35") +
  scale_fill_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_x_continuous(
    expand = expansion(mult = c(0, 0.18)),        # room for the text labels
    labels = function(x) paste0(x, "%")
  ) +
  labs(
    title    = "Variable Importance - GBM",
    subtitle = "Relative influence (%) across all boosting iterations",
    x        = "Relative Influence (%)",
    y        = NULL
  ) +
  theme_report()

ggsave("Plots/supervised_p7_varImportance_gbm.png", p7,
       width = 8, height = 6, dpi = 200, bg = "white")
print(p7)


# ── Final model comparison table ─────────────────────────────────────────────

final_four_model_comparison <- data.frame(
  Model = c("Logistic (no country)", "Logistic (with country)", "LDA",
            "Random Forest", "GBM"),
  AUC   = round(c(auc_logistic_without_country, auc_logistic_with_country, auc_lda,
                  auc_rf, auc_gbm), 4)
)
cat("\n── Final model comparison ──\n")
print(final_four_model_comparison, row.names = FALSE)
cat("\nBest model:", final_four_model_comparison$Model[which.max(final_four_model_comparison$AUC)], "\n")


# ── STEP 9: Robustness Check - Alternative target (0-10 impact battery) ───────
#
# Primary target used "how many should be allowed" (imsmetn, imdfetn, impcntr) - scale 1-4.
# Alternative target uses "impact assessment" (imbgeco, imueclt, imwbcnt) - scale 0-10.
# Higher score on impact items = MORE positive toward immigration (opposite direction).
# We flip: below median = hostile_impact (1), at/above median = tolerant (0).
#
# If AUC is similar → primary result is robust across both measurement dimensions.
# If AUC differs   → the two batteries measure genuinely different constructs (also a finding).

# Build dataset with predictors + robustness items from the cleaned df
robustness_predictor_vars   <- c(predictor_vars, robustness_vars)
df_rob     <- df[, c(robustness_predictor_vars)]
df_rob     <- na.omit(df_rob)

# Build alternative binary target
# Average the 3 impact items (all 0-10, higher = pro-immigration)
df_rob$composite_impact_score   <- rowMeans(df_rob[, robustness_vars], na.rm = FALSE)
# Flip: low impact score = more hostile
impact_median_cutoff       <- median(df_rob$composite_impact_score, na.rm = TRUE)
df_rob$hostile_impact <- as.factor(ifelse(df_rob$composite_impact_score < impact_median_cutoff, 1, 0))

cat("\n── Robustness target ──\n")
cat("Median impact threshold:", impact_median_cutoff, "\n")
print(table(df_rob$hostile_impact))
cat("Class proportions (%):",
    round(prop.table(table(df_rob$hostile_impact)) * 100, 1), "\n")

# Apply same encoding as main model
df_rob$cntry   <- relevel(factor(df_rob$cntry),   ref = "IT")
df_rob$gndr    <- factor(df_rob$gndr)
df_rob$rlgblg  <- factor(df_rob$rlgblg)
df_rob$brncntr <- factor(df_rob$brncntr)
df_rob$pdwrk   <- factor(df_rob$pdwrk)
df_rob$uempla  <- factor(df_rob$uempla)

# Drop raw score and robustness item columns - keep predictors + target only
df_rob <- df_rob[, c(predictor_vars, "hostile_impact")]

# Train/test split using same seed as main model
set.seed(77)
rob_idx    <- createDataPartition(df_rob$hostile_impact, p = 0.80, list = FALSE)
rob_train  <- df_rob[ rob_idx, ]
rob_test   <- df_rob[-rob_idx, ]

cat("Robustness dataset rows - train:", nrow(rob_train), "| test:", nrow(rob_test), "\n")

# Refit GBM with same hyperparameters on the alternative target
set.seed(77)
gbm_robustness_model <- gbm(
  as.numeric(as.character(hostile_impact)) ~ .,
  data              = rob_train,
  distribution      = "bernoulli",
  n.trees           = 1000,
  interaction.depth = 4,
  shrinkage         = 0.05,
  n.minobsinnode    = 20,
  cv.folds          = 5,
  verbose           = FALSE
)

best_trees_rob <- gbm.perf(gbm_robustness_model, method = "cv", plot.it = FALSE)
prob_robustness       <- predict(gbm_robustness_model, newdata = rob_test,
                          n.trees = best_trees_rob, type = "response")
roc_robustness        <- roc(rob_test$hostile_impact, prob_robustness, quiet = TRUE)
auc_robustness        <- as.numeric(auc(roc_robustness))

cat("\n── Robustness check (GBM on impact battery) ──\n")
cat("AUC (primary target):    ", round(auc_gbm, 4), "\n")
cat("AUC (robustness target): ", round(auc_robustness,  4), "\n")
cat("Difference:              ", round(auc_robustness - auc_gbm, 4), "\n")


# ── STEP 10: Cross-Validation - 10-fold CV on best model (GBM) ───────────────
#
# Rigorous performance estimate using the full cleaned dataset (df_model).
# We fix the GBM hyperparameters to the values found optimal in Step 8 (n.trees = gbm_optimal_tree_count,
# interaction.depth=4, shrinkage=0.05, n.minobsinnode=20) so CV evaluates
# performance, not hyperparameter search.
#
# Runtime warning: expect 5-10 minutes. Each fold re-fits a GBM.

cat("\n── Step 10: 10-fold cross-validation (GBM) - this may take several minutes ──\n")

cv_control_10fold <- trainControl(
  method          = "cv",
  number          = 10,
  summaryFunction = twoClassSummary,
  classProbs      = TRUE,
  savePredictions = "final"
)

# caret needs factor levels that are valid R names
# Current levels are "0" and "1" - rename to "perm" (permissive) and "rest" (restrictionist)
cv_model_data        <- df_model
levels(cv_model_data$restrictionist) <- c("perm", "rest")
cv_model_data$restrictionist <- relevel(cv_model_data$restrictionist, ref = "rest")

set.seed(77)
gbm_cv_results <- train(
  restrictionist ~ .,
  data      = cv_model_data,
  method    = "gbm",
  metric    = "ROC",
  trControl = cv_control_10fold,
  tuneGrid  = data.frame(
    n.trees           = gbm_optimal_tree_count,   # optimal from Step 8 CV
    interaction.depth = 4,
    shrinkage         = 0.05,
    n.minobsinnode    = 20
  ),
  verbose   = FALSE
)

cv_auc    <- gbm_cv_results$results$ROC
cv_auc_sd <- gbm_cv_results$results$ROCSD

cat("\n── 10-fold CV results (GBM, fixed hyperparameters) ──\n")
cat("Mean AUC:", round(cv_auc, 4), "\n")
cat("SD AUC:  ", round(cv_auc_sd, 4), "\n")
cat("95% CI:  [",
    round(cv_auc - 1.96 * cv_auc_sd, 4), ",",
    round(cv_auc + 1.96 * cv_auc_sd, 4), "]\n")
