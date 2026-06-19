# =============================================================================
# REPORT 2 - UNSUPERVISED LEARNING
# Mapping Europe's Political Soul
# ESS Round 11 (ESS11e04_1.csv)
# Statistical Learning | Prof. Silvia Salini | University of Milan
# =============================================================================

# ── STEP 1: Environment Setup ─────────────────────────────────────────────────

# Install required packages (run once for reproducibility, then comment out)
# install.packages(c("tidyverse", "factoextra", "cluster", "ggrepel", "dendextend"))

library(tidyverse)    # data wrangling (also loads ggplot2)
library(factoextra)   # PCA visualization: fviz_eig, fviz_pca_biplot, fviz_nbclust
library(cluster)      # silhouette scores
library(ggrepel)      # non-overlapping country labels on biplots
library(dendextend)   # colored dendrograms

# Set working directory to project root (adjust path if needed, or open via .Rproj)
setwd("d:/University/Master's Degree/University of Milan/1st Year/Machine Learning & Statistical Learning/Statistical Learning Module/Project")

# Prevent Rplots.pdf creation in non-interactive sessions
pdf(NULL)

# Load the dataset
ess_raw_50k <- read.csv("Dataset/ESS11e04_1.csv")

# Confirm load
cat("Raw Dimensions:", dim(ess_raw_50k), "\n")          # Expect 50116 rows x 691 columns
cat("Number of Countries:", length(unique(ess_raw_50k$cntry)), "\n")   # Expect 30


# ── STEP 2: Variable Selection and Country-Level Aggregation ──────────────────
#
# Unit of analysis: 30 European countries.
# We convert the 50k individual-level dataset into a 30 x 19 matrix of
# country-level attitude means, then apply PCA and clustering to those means.
#
# 19 variables organized into 5 thematic blocks:
#   Block A (Institutional Trust): trstprl, trstlgl, trstplc, trstplt, trstprt
#   Block B (Political Satisfaction): stfgov, stfdem, stfeco, stfhlth
#   Block C (Immigration Attitudes): imsmetn, imdfetn, imbgeco, imwbcnt
#   Block D (Wellbeing & Social): happy, ppltrst, sclmeet
#   Block E (Political Positioning): lrscale, polintr, euftf
#
# Scale notes:
#   0-10 scale variables  → Refusal=77, Don't know=88, No answer=99
#   1-4 short-scale vars  → Refusal=7,  Don't know=8,  No answer=9

attitude_vars <- c(
  # Block A — Institutional Trust (0-10)
  "trstprl",   # Trust in country's parliament
  "trstlgl",   # Trust in the legal system
  "trstplc",   # Trust in the police
  "trstplt",   # Trust in politicians
  "trstprt",   # Trust in political parties
  # Block B — Political Satisfaction (0-10)
  "stfgov",    # Satisfaction with the national government
  "stfdem",    # Satisfaction with the way democracy works
  "stfeco",    # Satisfaction with the state of economy in country
  "stfhlth",   # Satisfaction with the state of health services in country
  # Block C — Immigration Attitudes (mixed scales)
  "imsmetn",   # Allow many/few immigrants of same race/ethnic group (1-4)
  "imdfetn",   # Allow many/few immigrants of different race/ethnic group (1-4)
  "imbgeco",   # Immigration good or bad for economy (0-10)
  "imwbcnt",   # Immigrants make country a better or worse place (0-10)
  # Block D — Wellbeing & Social (0-10 / 1-7)
  "happy",     # How happy are you (0-10)
  "ppltrst",   # Most people can be trusted or not (0-10)
  "sclmeet",   # How often socially meet with friends, relatives, colleagues (1-7)
  # Block E — Political Positioning
  "lrscale",   # Placement on left-right scale (0-10)
  "polintr",   # How interested in politics (1-4)
  "euftf"      # EU unification: go further or not (0-10)
)

# Subset raw data to country + 19 attitude variables
ess_subset_attitudes <- ess_raw_50k[, c("cntry", attitude_vars)]
cat("\nSubset dimensions:", dim(ess_subset_attitudes), "\n")


# ── STEP 2 (cont.): Per-Variable NA Replacement ───────────────────────────────
#
# ESS uses different missing codes depending on the variable's scale.
# We NEVER apply a generic recode - we go variable by variable.
# Group 1: 0-10 scale → special codes are 77, 88, 99
# Group 2: 1-4 short scale → special codes are 7, 8, 9

codes_77_88_99 <- c(
  "trstprl", "trstlgl", "trstplc", "trstplt", "trstprt",  # Block A
  "stfgov",  "stfdem",  "stfeco",  "stfhlth",              # Block B
  "imbgeco", "imwbcnt",                                    # Block C (0-10 items only)
  "happy",   "ppltrst", "sclmeet",                         # Block D
  "lrscale", "euftf"                                       # Block E
)

ess_subset_attitudes[codes_77_88_99] <- lapply(ess_subset_attitudes[codes_77_88_99], function(x) {
  x[x %in% c(77, 88, 99)] <- NA
  x
})

# Group 2 — special codes are 7, 8, 9
codes_7_8_9 <- c(
  "imsmetn", "imdfetn",   # Block C: restrictionism items (1-4)
  "polintr"               # Block E: political interest (1-4)
)

ess_subset_attitudes[codes_7_8_9] <- lapply(ess_subset_attitudes[codes_7_8_9], function(x) {
  x[x %in% c(7, 8, 9)] <- NA
  x
})


# ── STEP 2 (cont.): Valid Range Enforcement ───────────────────────────────────
#
# Belt-and-suspenders check: zero out anything still outside the documented valid range.
# This catches any edge cases not handled by the code removal above.

valid_ranges_attitudes <- list(
  trstprl = c(0, 10),
  trstlgl = c(0, 10),
  trstplc = c(0, 10),
  trstplt = c(0, 10),
  trstprt = c(0, 10),
  stfgov  = c(0, 10),
  stfdem  = c(0, 10),
  stfeco  = c(0, 10),
  stfhlth = c(0, 10),
  imsmetn = c(1, 4),
  imdfetn = c(1, 4),
  imbgeco = c(0, 10),
  imwbcnt = c(0, 10),
  happy   = c(0, 10),
  ppltrst = c(0, 10),
  sclmeet = c(1, 7),
  lrscale = c(0, 10),
  polintr = c(1, 4),
  euftf   = c(0, 10)
)

for (var in names(valid_ranges_attitudes)) {
  lo <- valid_ranges_attitudes[[var]][1]
  hi <- valid_ranges_attitudes[[var]][2]
  ess_subset_attitudes[[var]][ess_subset_attitudes[[var]] < lo | ess_subset_attitudes[[var]] > hi] <- NA
}


# ── STEP 2 (cont.): Country-Level Aggregation ────────────────────────────────
#
# For each country, compute the column mean ignoring NAs.
# Result: a 30 x 19 matrix. Each row = a country, each column = mean attitude.

country_attitude_means <- ess_subset_attitudes %>%
  group_by(cntry) %>%
  summarise(across(all_of(attitude_vars), ~ mean(.x, na.rm = TRUE)), .groups = "drop")

cat("\n── Country-level mean matrix (30 x 19) ──\n")
cat("Dimensions:", dim(country_attitude_means), "\n")
print(as.data.frame(country_attitude_means), digits = 3, row.names = FALSE)

# Check for any country with fully missing variable (should be none)
missing_country_means_check <- colSums(is.na(country_attitude_means[, -1]))
if (any(missing_country_means_check > 0)) {
  cat("\nWARNING: missing country means for:\n")
  print(missing_country_means_check[missing_country_means_check > 0])
} else {
  cat("\nNo fully missing country-variable cells. Matrix is complete.\n")
}


# ── Shared palette & theme (define ONCE here, used by all plots) ──────────────

CLR_LO <- "#74add1"   # muted blue  (low / negative pole)
CLR_HI <- "#d73027"   # red-orange  (high / positive pole)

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


# ── STEP 3: Principal Component Analysis (PCA) ───────────────────────────────
#
# We standardize (scale = TRUE) all 19 variables before PCA because they are
# on different scales (0-10 vs 1-4 vs 1-7). Without scaling, variables with
# larger variance would dominate the components purely due to unit differences.
#
# Input: the 30 x 19 standardized matrix (countries x attitude means).
# The row names are the country codes so biplots are directly labelled.

# Set row names to country codes (needed for biplot labels)
country_mean_matrix <- as.data.frame(country_attitude_means)
rownames(country_mean_matrix) <- country_mean_matrix$cntry
country_mean_matrix$cntry <- NULL   # drop the grouping column; keep only 19 numeric cols

pca_attitude_model <- prcomp(country_mean_matrix, center = TRUE, scale. = TRUE)

# ── Variance explained ────────────────────────────────────────────────────────
pca_attitude_summary <- summary(pca_attitude_model)

cat("\n── PCA: Importance of Components ──\n")
print(pca_attitude_summary$importance[, 1:10])   # show first 10 PCs

pca_proportion_variance <- pca_attitude_summary$importance["Proportion of Variance", ]
pca_cumulative_variance <- pca_attitude_summary$importance["Cumulative Proportion", ]

cat("\nPC1 variance explained:", round(pca_proportion_variance[1] * 100, 1), "%\n")
cat("PC2 variance explained:", round(pca_proportion_variance[2] * 100, 1), "%\n")
cat("PC3 variance explained:", round(pca_proportion_variance[3] * 100, 1), "%\n")
cat("PC1+PC2 cumulative:    ", round(pca_cumulative_variance[2] * 100, 1), "%\n")
cat("PC1+PC2+PC3 cumulative:", round(pca_cumulative_variance[3] * 100, 1), "%\n")

# ── Loadings (rotation matrix) ────────────────────────────────────────────────
cat("\n── PC1, PC2, and PC3 Loadings (all 19 variables) ──\n")
pca_loadings_df <- data.frame(
  variable = rownames(pca_attitude_model$rotation),
  PC1      = round(pca_attitude_model$rotation[, 1], 3),
  PC2      = round(pca_attitude_model$rotation[, 2], 3),
  PC3      = round(pca_attitude_model$rotation[, 3], 3)
)
pca_loadings_sorted_pc1 <- pca_loadings_df[order(abs(pca_loadings_df$PC1), decreasing = TRUE), ]
print(pca_loadings_sorted_pc1, row.names = FALSE)

# ── PC scores for each country (used for clustering) ─────────────────────────
pca_country_scores_df <- as.data.frame(pca_attitude_model$x)
pca_country_scores_df$cntry <- rownames(pca_country_scores_df)

cat("\n── PC1, PC2, and PC3 scores by country ──\n")
pca_country_scores_ordered <- pca_country_scores_df[order(pca_country_scores_df$PC1), c("cntry", "PC1", "PC2", "PC3")]
print(pca_country_scores_ordered, digits = 3, row.names = FALSE)

cat("\n── Italy's PC scores ──\n")
pca_italy_scores <- pca_country_scores_df[pca_country_scores_df$cntry == "IT", ]
cat("PC1:", round(pca_italy_scores$PC1, 3), "\n")
cat("PC2:", round(pca_italy_scores$PC2, 3), "\n")
cat("PC3:", round(pca_italy_scores$PC3, 3), "\n")


# ── PLOT 1: Scree Plot ────────────────────────────────────────────────────────

pca_scree_variance_df <- data.frame(
  PC          = paste0("PC", 1:length(pca_proportion_variance)),
  prop_var    = as.numeric(pca_proportion_variance) * 100,
  cumulative  = as.numeric(pca_cumulative_variance) * 100
) %>%
  mutate(PC = factor(PC, levels = PC))   # preserve ordering

# Only show first 10 PCs for readability
pca_scree_variance_top10 <- head(pca_scree_variance_df, 10)

p1 <- ggplot(pca_scree_variance_top10, aes(x = PC)) +
  geom_col(aes(y = prop_var, fill = prop_var), width = 0.65) +
  geom_line(aes(y = cumulative, group = 1), colour = "grey35",
            linewidth = 0.9, linetype = "dashed") +
  geom_point(aes(y = cumulative), colour = "grey35", size = 2.5) +
  geom_text(aes(y = prop_var + 0.8, label = paste0(round(prop_var, 1), "%")),
            size = 3.2, colour = "grey30") +
  scale_fill_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_y_continuous(
    name   = "Individual variance explained (%)",
    limits = c(0, 105),
    expand = expansion(mult = c(0, 0.02)),
    sec.axis = sec_axis(~ ., name = "Cumulative variance (%)")
  ) +
  labs(
    title    = "PCA Scree Plot - Country-Level Attitude Dimensions",
    subtitle = "Bars = individual variance; dashed line = cumulative variance",
    x        = NULL,
    caption  = "ESS Round 11 | 30 countries x 19 attitude variables"
  ) +
  theme_report() +
  theme(panel.grid.major.x = element_blank())

ggsave("Plots/unsupervised_p1_scree.png", p1, width = 8, height = 5, dpi = 200, bg = "white")
print(p1)
cat("\nScree plot saved -> Plots/unsupervised_p1_scree.png\n")


# ── PLOT 2: PC Score Plot (countries in PC1-PC2 space, labelled) ──────────────

# Axis labels with % variance
pca_pc1_axis_label <- paste0("PC1 (", round(pca_proportion_variance[1] * 100, 1), "% variance)")
pca_pc2_axis_label <- paste0("PC2 (", round(pca_proportion_variance[2] * 100, 1), "% variance)")

# Highlight Italy with a different colour for visibility
pca_country_scores_df$is_italy <- ifelse(pca_country_scores_df$cntry == "IT", "Italy", "Other")

p2 <- ggplot(pca_country_scores_df, aes(x = PC1, y = PC2, label = cntry)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "grey70", linewidth = 0.4) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "grey70", linewidth = 0.4) +
  geom_point(aes(colour = is_italy), size = 3.2) +
  geom_text_repel(
    size          = 3.5,
    fontface      = "bold",
    box.padding   = 0.4,
    point.padding = 0.3,
    segment.color = "grey60",
    segment.size  = 0.3,
    max.overlaps  = 30
  ) +
  scale_colour_manual(values = c("Italy" = CLR_HI, "Other" = CLR_LO),
                      guide = "none") +
  labs(
    title    = "Country Positions in PC1-PC2 Space",
    subtitle = "Each point = one of 30 European countries; IT highlighted in red",
    x        = pca_pc1_axis_label,
    y        = pca_pc2_axis_label,
    caption  = "ESS Round 11 | PCA on 19 country-level attitude means"
  ) +
  theme_report()

ggsave("Plots/unsupervised_p2_pca_scores.png", p2, width = 9, height = 7, dpi = 200, bg = "white")
print(p2)
cat("Score plot saved -> Plots/unsupervised_p2_pca_scores.png\n")


# ── PLOT 3: Loading Plot (variable contributions to PC1 and PC2) ──────────────
#
# A loading plot shows which attitude dimensions drive each component.
# Variables with large negative PC1 loadings define the "high-trust / satisfied" pole.
# Variables with large positive PC1 loadings define the "distrust / restrictionist" pole.

pca_loadings_plot_df <- data.frame(
  variable = rownames(pca_attitude_model$rotation),
  PC1      = pca_attitude_model$rotation[, 1],
  PC2      = pca_attitude_model$rotation[, 2]
)

# Block membership for colouring the arrows
attitude_block_labels <- c(
  trstprl = "A: Institutional Trust",
  trstlgl = "A: Institutional Trust",
  trstplc = "A: Institutional Trust",
  trstplt = "A: Institutional Trust",
  trstprt = "A: Institutional Trust",
  stfgov  = "B: Political Satisfaction",
  stfdem  = "B: Political Satisfaction",
  stfeco  = "B: Political Satisfaction",
  stfhlth = "B: Political Satisfaction",
  imsmetn = "C: Immigration Attitudes",
  imdfetn = "C: Immigration Attitudes",
  imbgeco = "C: Immigration Attitudes",
  imwbcnt = "C: Immigration Attitudes",
  happy   = "D: Wellbeing & Social",
  ppltrst = "D: Wellbeing & Social",
  sclmeet = "D: Wellbeing & Social",
  lrscale = "E: Political Positioning",
  polintr = "E: Political Positioning",
  euftf   = "E: Political Positioning"
)

attitude_block_palette <- c(
  "A: Institutional Trust"   = "#4575b4",
  "B: Political Satisfaction" = "#91bfdb",
  "C: Immigration Attitudes" = "#d73027",
  "D: Wellbeing & Social"    = "#74add1",
  "E: Political Positioning" = "#fc8d59"
)

pca_loadings_plot_df$block <- attitude_block_labels[pca_loadings_plot_df$variable]

p3 <- ggplot(pca_loadings_plot_df, aes(x = PC1, y = PC2, colour = block)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "grey70", linewidth = 0.4) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "grey70", linewidth = 0.4) +
  geom_segment(aes(x = 0, y = 0, xend = PC1, yend = PC2),
               arrow = arrow(length = unit(0.2, "cm"), type = "open"),
               linewidth = 0.8) +
  geom_text_repel(aes(label = variable),
                  size          = 3.2,
                  box.padding   = 0.35,
                  point.padding = 0.2,
                  segment.size  = 0.25,
                  max.overlaps  = 30) +
  scale_colour_manual(values = attitude_block_palette, name = "Block") +
  labs(
    title    = "PCA Loading Plot - Variable Contributions to PC1 and PC2",
    subtitle = "Arrow direction = variable's alignment with each component; length = contribution strength",
    x        = pca_pc1_axis_label,
    y        = pca_pc2_axis_label,
    caption  = "ESS Round 11 | 19 attitude variables"
  ) +
  theme_report() +
  theme(legend.position = "right")

ggsave("Plots/unsupervised_p3_loadings.png", p3, width = 9, height = 7, dpi = 200, bg = "white")
print(p3)
cat("Loading plot saved -> Plots/unsupervised_p3_loadings.png\n")


# ── STEP 4: K-Means Clustering on PC Scores ──────────────────────────────────
#
# We cluster on the first 3 PC scores rather than all 19 raw variables because:
#   1. PCA has already removed noise and multicollinearity.
#   2. The elbow/silhouette on PC scores is cleaner and more interpretable.
#
# We test k = 2 through 6, evaluate with the elbow (WSS) and silhouette,
# then fit the final K-Means with the chosen k.

# Extract PC scores for clustering (use first 3 PCs)
pca_first_3_pc_scores <- pca_attitude_model$x[, 1:3]

cat("\n── K-Means: Testing k = 2 to 6 (elbow + silhouette) ──\n")


# ── PLOT 4: Elbow curve (WSS) ─────────────────────────────────────────────────

set.seed(77)
kmeans_within_ss_values <- sapply(2:6, function(k) {
  kmeans(pca_first_3_pc_scores, centers = k, nstart = 50, iter.max = 200)$tot.withinss
})

kmeans_elbow_evaluation_df <- data.frame(k = 2:6, wss = kmeans_within_ss_values)
cat("WSS by k:\n")
print(kmeans_elbow_evaluation_df, row.names = FALSE)

p4 <- ggplot(kmeans_elbow_evaluation_df, aes(x = k, y = wss)) +
  geom_line(colour = "grey50", linewidth = 0.8) +
  geom_point(aes(colour = wss), size = 4) +
  scale_colour_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_x_continuous(breaks = 2:6) +
  labs(
    title    = "K-Means Elbow Curve - Within-Cluster Sum of Squares",
    subtitle = "Clustering on first 3 PC scores | look for the elbow to select k",
    x        = "Number of clusters (k)",
    y        = "Total within-cluster SS",
    caption  = "ESS Round 11 | 30 countries"
  ) +
  theme_report() +
  theme(panel.grid.major.x = element_blank())

ggsave("Plots/unsupervised_p4_elbow.png", p4, width = 7, height = 5, dpi = 200, bg = "white")
print(p4)
cat("Elbow plot saved -> Plots/unsupervised_p4_elbow.png\n")


# ── PLOT 5: Silhouette scores ─────────────────────────────────────────────────

set.seed(77)
kmeans_silhouette_values <- sapply(2:6, function(k) {
  km  <- kmeans(pca_first_3_pc_scores, centers = k, nstart = 50, iter.max = 200)
  sil <- silhouette(km$cluster, dist(pca_first_3_pc_scores))
  mean(sil[, 3])   # mean silhouette width
})

kmeans_silhouette_evaluation_df <- data.frame(k = 2:6, avg_silhouette = kmeans_silhouette_values)
cat("\nAverage silhouette width by k:\n")
print(kmeans_silhouette_evaluation_df, row.names = FALSE, digits = 4)

p5 <- ggplot(kmeans_silhouette_evaluation_df, aes(x = k, y = avg_silhouette)) +
  geom_line(colour = "grey50", linewidth = 0.8) +
  geom_point(aes(colour = avg_silhouette), size = 4) +
  scale_colour_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_x_continuous(breaks = 2:6) +
  labs(
    title    = "Average Silhouette Width by Number of Clusters",
    subtitle = "Higher = better cluster separation | peak k = optimal choice",
    x        = "Number of clusters (k)",
    y        = "Average silhouette width",
    caption  = "ESS Round 11 | 30 countries"
  ) +
  theme_report() +
  theme(panel.grid.major.x = element_blank())

ggsave("Plots/unsupervised_p5_silhouette.png", p5, width = 7, height = 5, dpi = 200, bg = "white")
print(p5)
cat("Silhouette plot saved -> Plots/unsupervised_p5_silhouette.png\n")


# ── Select optimal k and fit final K-Means ────────────────────────────────────
#
# Decision rule: statistical optimality (silhouette) + substantive interpretability.
#
# Silhouette selects k=2 (0.441) - reflecting the dominant PC1 axis (56.5% of
# variance), which cleanly separates Western/Nordic high-trust countries from
# the rest. This is a valid and defensible finding in itself.
#
# However, k=2 produces a cluster of 20 that lumps together very different
# countries: Hungary, Estonia, UK, and Ukraine in the same group.
# For a report about "mapping Europe's political soul", k=4 offers more granular
# and substantively richer groupings (Nordic/Alpine, Western, Southern/Balkan,
# Eastern) while remaining within the elbow curve's meaningful range.
# The silhouette drop from k=2 to k=4 (0.441 to 0.337) is modest and acceptable
# given the clear political geography story that k=4 reveals.
#
#   - We show both the statistical optimum (k=2) and the interpretive choice (k=4).
#   - We do not pretend k=4 is statistically superior;
#     analytically more informative for this specific research question.

kmeans_statistical_optimal_k   <- kmeans_silhouette_evaluation_df$k[which.max(kmeans_silhouette_evaluation_df$avg_silhouette)]
kmeans_interpretive_k   <- 4     # substantively richer than k=2 for political geography
kmeans_final_k <- kmeans_interpretive_k

cat("\n── K-Means k selection ──\n")
cat("Statistical optimum (max silhouette):", kmeans_statistical_optimal_k,
    "| silhouette =", round(max(kmeans_silhouette_values), 4), "\n")
cat("Interpretive choice (substantive granularity): k =", kmeans_interpretive_k,
    "| silhouette =", round(kmeans_silhouette_values[kmeans_silhouette_evaluation_df$k == kmeans_interpretive_k], 4), "\n")
cat("Using k =", kmeans_final_k, "for cluster characterization.\n")

# Fit final K-Means with optimal k, nstart=100 for stability
set.seed(77)
kmeans_final_fit <- kmeans(pca_first_3_pc_scores,
                   centers  = kmeans_final_k,
                   nstart   = 100,
                   iter.max = 200)

# Attach cluster assignment to pca_country_scores_df data frame
pca_country_scores_df$km_cluster <- factor(kmeans_final_fit$cluster)

cat("\n── K-Means cluster assignment ──\n")
kmeans_country_assignments_df <- pca_country_scores_df[order(pca_country_scores_df$km_cluster, pca_country_scores_df$cntry),
                            c("cntry", "km_cluster", "PC1", "PC2", "PC3")]
print(kmeans_country_assignments_df, digits = 3, row.names = FALSE)

cat("\n── Italy's K-Means cluster ──\n")
kmeans_italy_cluster <- pca_country_scores_df[pca_country_scores_df$cntry == "IT", "km_cluster"]
cat("Italy is in K-Means cluster:", as.character(kmeans_italy_cluster), "\n")

cat("\n── Countries per K-Means cluster ──\n")
kmeans_countries_by_cluster <- split(pca_country_scores_df$cntry, pca_country_scores_df$km_cluster)
for (cl in names(kmeans_countries_by_cluster)) {
  cat("Cluster", cl, ":", paste(sort(kmeans_countries_by_cluster[[cl]]), collapse = ", "), "\n")
}


# ── PLOT 6: K-Means biplot (countries in PC1-PC2, colored by cluster) ────────

# Custom cluster color palette (accessible, distinct)
cluster_colors_palette <- c("#4575b4", "#d73027", "#fc8d59", "#74add1", "#1a9850")[1:kmeans_final_k]

p6 <- ggplot(pca_country_scores_df, aes(x = PC1, y = PC2, colour = km_cluster, label = cntry)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "grey70", linewidth = 0.4) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "grey70", linewidth = 0.4) +
  geom_point(size = 4.5, alpha = 0.9) +
  geom_text_repel(
    size          = 3.5,
    fontface      = "bold",
    box.padding   = 0.45,
    point.padding = 0.35,
    segment.color = "grey55",
    segment.size  = 0.35,
    max.overlaps  = 30
  ) +
  scale_colour_manual(
    values = cluster_colors_palette,
    name   = paste0("K-Means\ncluster (k=", kmeans_final_k, ")")
  ) +
  labs(
    title    = paste0("K-Means Clustering (k=", kmeans_final_k, ") in PC1-PC2 Space"),
    subtitle = "Each point = one European country; colours = cluster membership",
    x        = pca_pc1_axis_label,
    y        = pca_pc2_axis_label,
    caption  = "ESS Round 11 | Clustering on first 3 PC scores"
  ) +
  theme_report() +
  theme(legend.position = "right")

ggsave("Plots/unsupervised_p6_kmeans_biplot.png", p6,
       width = 9, height = 7, dpi = 200, bg = "white")
print(p6)
cat("K-Means biplot saved -> Plots/unsupervised_p6_kmeans_biplot.png\n")


# ── STEP 5: Hierarchical Clustering ──────────────────────────────────────────
#
# We compute Euclidean distances on the SCALED (standardized) country-level data
# (not on PC scores, to keep this method methodologically independent of PCA)
# and apply Ward's D2 linkage - which minimizes the total within-cluster variance
# at each merge step, producing compact and well-separated clusters.
#
# We cut the dendrogram at the same k as K-Means to directly compare groupings.
# Agreement between the two methods is the robustness check.

# Scaled input matrix for hierarchical clustering
scaled_country_attitudes_matrix <- scale(country_mean_matrix)

# Distance matrix and hierarchical clustering
hierarchical_distance_matrix  <- dist(scaled_country_attitudes_matrix, method = "euclidean")
hierarchical_clustering_fit    <- hclust(hierarchical_distance_matrix, method = "ward.D2")

cat("\n── Hierarchical Clustering (Ward's D2) ──\n")
cat("Method:", hierarchical_clustering_fit$method, "\n")
cat("Distance:", attr(hierarchical_distance_matrix, "method"), "\n")

# Cut dendrogram at same k as K-Means
hierarchical_clusters_raw <- cutree(hierarchical_clustering_fit, k = kmeans_final_k)
pca_country_scores_df$hc_cluster <- factor(hierarchical_clusters_raw[rownames(pca_country_scores_df)])

cat("\n── Hierarchical cluster assignment ──\n")
hierarchical_country_assignments_df <- pca_country_scores_df[order(pca_country_scores_df$hc_cluster, pca_country_scores_df$cntry),
                             c("cntry", "hc_cluster", "km_cluster")]
print(hierarchical_country_assignments_df, row.names = FALSE)

cat("\n── Italy's Hierarchical cluster ──\n")
hierarchical_italy_cluster <- pca_country_scores_df[pca_country_scores_df$cntry == "IT", "hc_cluster"]
cat("Italy is in Hierarchical cluster:", as.character(hierarchical_italy_cluster), "\n")

# Agreement between K-Means and Hierarchical (without assuming label alignment)
cluster_comparison_cross_table <- table(KMeans = pca_country_scores_df$km_cluster, Hierarchical = pca_country_scores_df$hc_cluster)
cat("\n── Cluster cross-tabulation (K-Means vs Hierarchical) ──\n")
print(cluster_comparison_cross_table)

# Count countries that switch clusters (off-diagonal cells)
total_country_count    <- nrow(pca_country_scores_df)
cluster_agreement_count <- sum(apply(cluster_comparison_cross_table, 1, max))  # greedy best-match per row
cat("Countries in agreed clusters (greedy match):", cluster_agreement_count,
    "/", total_country_count, "\n")
cat("Countries that switch methods:", total_country_count - cluster_agreement_count, "\n")

cat("\n── Countries per Hierarchical cluster ──\n")
hierarchical_countries_by_cluster <- split(pca_country_scores_df$cntry, pca_country_scores_df$hc_cluster)
for (cl in names(hierarchical_countries_by_cluster)) {
  cat("Cluster", cl, ":", paste(sort(hierarchical_countries_by_cluster[[cl]]), collapse = ", "), "\n")
}


# ── PLOT 7: Dendrogram (colored by cluster) ──────────────────────────────────

hierarchical_dendrogram_raw <- as.dendrogram(hierarchical_clustering_fit)

# Retain dendextend colored object
hierarchical_dendrogram_colored <- hierarchical_dendrogram_raw %>%
  color_branches(k = kmeans_final_k, col = cluster_colors_palette) %>%
  color_labels(k  = kmeans_final_k, col = cluster_colors_palette)

# Height at which to cut the tree for kmeans_final_k clusters
dend_cut_height <- hierarchical_clustering_fit$height[
  length(hierarchical_clustering_fit$height) - kmeans_final_k + 1
]

p7 <- fviz_dend(
  hierarchical_clustering_fit,
  k                 = kmeans_final_k,
  k_colors          = cluster_colors_palette,
  color_labels_by_k = TRUE,
  rect              = TRUE,
  rect_fill         = FALSE,
  rect_border       = cluster_colors_palette,
  horiz             = FALSE,
  type              = "rectangle",
  main              = "",    # titles applied via labs() below for consistency
  xlab              = "",
  ylab              = ""
) +
  geom_hline(yintercept = dend_cut_height,
             linetype = "dashed", colour = "grey40", linewidth = 0.7) +
  labs(
    title    = paste0("Hierarchical Clustering Dendrogram (Ward's D2, k=", kmeans_final_k, ")"),
    subtitle = "ESS Round 11 | 30 countries \u00d7 19 attitude variables | Euclidean distance",
    x        = NULL,
    y        = "Height (Ward's D2 criterion)",
    caption  = paste0("Dashed line = cut height for k=", kmeans_final_k, " clusters")
  ) +
  theme_report() +
  theme(
    axis.text.x        = element_text(angle = 45, hjust = 1, face = "bold", size = 10),
    panel.grid.major.x = element_blank()
  )

ggsave("Plots/unsupervised_p7_dendrogram.png", p7,
       width = 12, height = 7, dpi = 200, bg = "white")
print(p7)
cat("Dendrogram saved -> Plots/unsupervised_p7_dendrogram.png\n")


# ── STEP 6: Cluster Characterization ─────────────────────────────────────────
#
# For each K-Means cluster, compute the mean of every attitude variable.
# This produces a "cluster profile" showing what makes each cluster distinctive.
# We use K-Means labels as primary (more stable with nstart=100).

# Merge cluster labels back into country_attitude_means data frame
country_means_with_clusters <- country_attitude_means %>%
  left_join(
    pca_country_scores_df[, c("cntry", "km_cluster", "hc_cluster")],
    by = "cntry"
  )

# Calculate the mean of each raw attitude variable per K-Means cluster
# to profile the substantive values of each group.
cluster_raw_means_df <- country_means_with_clusters %>%
  group_by(km_cluster) %>%
  summarise(across(all_of(attitude_vars), ~ round(mean(.x, na.rm = TRUE), 3)),
            n_countries = n(),
            .groups = "drop")

cat("\n── Cluster Profiles (K-Means, mean of each attitude variable) ──\n")
print(as.data.frame(cluster_raw_means_df), row.names = FALSE)

# Transpose for readable comparison
cluster_raw_means_transposed <- as.data.frame(t(cluster_raw_means_df[, attitude_vars]))
colnames(cluster_raw_means_transposed) <- paste0("Cluster_", cluster_raw_means_df$km_cluster)
cluster_raw_means_transposed$variable  <- rownames(cluster_raw_means_transposed)
cluster_raw_means_transposed <- cluster_raw_means_transposed[, c("variable", colnames(cluster_raw_means_transposed)[1:(ncol(cluster_raw_means_transposed)-1)])]

cat("\n── Cluster Profiles - Transposed (variables as rows) ──\n")
print(cluster_raw_means_transposed, row.names = FALSE, digits = 3)

# Country membership per cluster
cat("\n── Country membership per K-Means cluster ──\n")
for (cl in sort(unique(country_means_with_clusters$km_cluster))) {
  members <- country_means_with_clusters$cntry[country_means_with_clusters$km_cluster == cl]
  cat("Cluster", cl, "(n=", length(members), "):",
      paste(sort(members), collapse = ", "), "\n")
}

# Key finding: Italy
cat("\n── Italy: Full Attitude Profile ──\n")
italy_profile <- country_means_with_clusters[country_means_with_clusters$cntry == "IT",
                                          c("cntry", attitude_vars, "km_cluster", "hc_cluster")]
print(t(italy_profile), quote = FALSE)


# ── PLOT 8: Cluster Profile Heatmap ──────────────────────────────────────────
#
# Heatmap of standardized cluster means - shows which variables are high/low
# in each cluster relative to the overall cross-country average.

# Compute cluster means on the standardized scale (so colours are comparable)
country_standardized_scores_df <- as.data.frame(scale(country_mean_matrix))
country_standardized_scores_df$cntry      <- rownames(country_standardized_scores_df)
country_standardized_scores_df$km_cluster <- pca_country_scores_df$km_cluster[match(country_standardized_scores_df$cntry, pca_country_scores_df$cntry)]

cluster_standardized_means_df <- country_standardized_scores_df %>%
  group_by(km_cluster) %>%
  summarise(across(all_of(attitude_vars), ~ round(mean(.x, na.rm = TRUE), 3)),
            .groups = "drop")

# Pivot to long for ggplot
cluster_standardized_means_long <- cluster_standardized_means_df %>%
  pivot_longer(cols = all_of(attitude_vars), names_to = "variable", values_to = "z_mean")

# Block ordering for y-axis
attitude_variable_ordering <- c("trstprl", "trstlgl", "trstplc", "trstplt", "trstprt",
               "stfgov", "stfdem", "stfeco", "stfhlth",
               "imsmetn", "imdfetn", "imbgeco", "imwbcnt",
               "happy", "ppltrst", "sclmeet",
               "lrscale", "polintr", "euftf")

cluster_standardized_means_long$variable <- factor(cluster_standardized_means_long$variable, levels = rev(attitude_variable_ordering))

p8 <- ggplot(cluster_standardized_means_long, aes(x = km_cluster, y = variable, fill = z_mean)) +
  geom_tile(colour = "white", linewidth = 0.6) +
  geom_text(aes(label = sprintf("%.2f", z_mean)),
            size = 3, colour = "grey20") +
  scale_fill_gradient2(
    low      = CLR_HI,
    mid      = "white",
    high     = CLR_LO,
    midpoint = 0,
    name     = "Z-score\n(cluster mean)"
  ) +
  labs(
    title    = "Cluster Attitude Profiles - Standardized Means",
    subtitle = "Red = below cross-country average; Blue = above average",
    x        = paste0("K-Means Cluster (k=", kmeans_final_k, ")"),
    y        = NULL,
    caption  = "ESS Round 11 | Each cell = cluster mean on standardized scale"
  ) +
  theme_report() +
  theme(
    panel.grid.major = element_blank(),
    axis.text.y      = element_text(size = 10)
  )

ggsave("Plots/unsupervised_p8_profile_heatmap.png", p8,
       width = 7, height = 8, dpi = 200, bg = "white")
print(p8)

cat("Profile heatmap saved -> Plots/unsupervised_p8_profile_heatmap.png\n")


# ── PLOT 9: Full Biplot (PCA arrows + country points colored by K-Means) ────
#
# The biplot overlays loading arrows (variable directions) and country score
# points - the centrepiece visualization of Report 2.
# We scale the arrows to fit the score space (standard biplot scaling).

biplot_arrow_expansion_scale <- 28   # tune to fit the plot space

biplot_country_scores_df <- pca_country_scores_df
biplot_variable_loadings_df <- data.frame(
  variable = rownames(pca_attitude_model$rotation),
  x_end    = pca_attitude_model$rotation[, 1] * biplot_arrow_expansion_scale,
  y_end    = pca_attitude_model$rotation[, 2] * biplot_arrow_expansion_scale,
  block    = attitude_block_labels[rownames(pca_attitude_model$rotation)]
)

p9 <- ggplot() +
  # Reference lines
  geom_hline(yintercept = 0, linetype = "dashed", colour = "grey75", linewidth = 0.4) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "grey75", linewidth = 0.4) +
  # Loading arrows
  geom_segment(data = biplot_variable_loadings_df,
               aes(x = 0, y = 0, xend = x_end, yend = y_end, colour = block),
               arrow = arrow(length = unit(0.18, "cm"), type = "open"),
               linewidth = 0.7, alpha = 0.75) +
  geom_text_repel(data = biplot_variable_loadings_df,
                  aes(x = x_end, y = y_end, label = variable, colour = block),
                  size         = 2.9,
                  box.padding  = 0.25,
                  max.overlaps = 30,
                  fontface     = "italic") +
  # Country points
  geom_point(data = biplot_country_scores_df,
             aes(x = PC1, y = PC2, fill = km_cluster),
             shape = 21, size = 4, colour = "white", stroke = 0.5) +
  geom_text_repel(data = biplot_country_scores_df,
                  aes(x = PC1, y = PC2, label = cntry, colour = km_cluster),
                  size          = 3.4,
                  fontface      = "bold",
                  box.padding   = 0.45,
                  point.padding = 0.3,
                  segment.size  = 0.3,
                  max.overlaps  = 30) +
  scale_fill_manual(
    values = cluster_colors_palette,
    name   = paste0("K-Means\ncluster (k=", kmeans_final_k, ")")
  ) +
  scale_colour_manual(
    values = c(cluster_colors_palette,
               "A: Institutional Trust"   = "#4575b4",
               "B: Political Satisfaction" = "#91bfdb",
               "C: Immigration Attitudes" = "#d73027",
               "D: Wellbeing & Social"    = "#74add1",
               "E: Political Positioning" = "#fc8d59"),
    guide = "none"
  ) +
  labs(
    title    = "PCA Biplot - Country Clusters and Attitude Dimensions",
    subtitle = "Points = countries colored by K-Means cluster; arrows = attitude variable loadings",
    x        = pca_pc1_axis_label,
    y        = pca_pc2_axis_label,
    caption  = "ESS Round 11 | 30 countries x 19 attitude variables"
  ) +
  theme_report() +
  theme(legend.position = "right")

ggsave("Plots/unsupervised_p9_biplot.png", p9,
       width = 11, height = 8.5, dpi = 200, bg = "white")
print(p9)
cat("Full biplot saved -> Plots/unsupervised_p9_biplot.png\n")




# ── Final Summary: Italy's Position and Cluster Narrative ────────────────────

cat("\n\n======================================================================\n")
cat("FINAL SUMMARY - Phase 2: Unsupervised Learning\n")
cat("======================================================================\n\n")

cat("── PCA Structure ──\n")
cat(sprintf("  PC1 explains %.1f%% of variance - primary axis\n",
            pca_proportion_variance[1] * 100))
cat(sprintf("  PC2 explains %.1f%% of variance - secondary axis\n",
            pca_proportion_variance[2] * 100))
cat(sprintf("  PC1+PC2 together: %.1f%% of total variance\n",
            pca_cumulative_variance[2] * 100))
cat(sprintf("  PC1+PC2+PC3:      %.1f%% of total variance\n",
            pca_cumulative_variance[3] * 100))

cat("\n── PC1 Top Loadings (by absolute magnitude) ──\n")
pca_top5_loadings_pc1 <- pca_loadings_df[order(abs(pca_loadings_df$PC1), decreasing = TRUE), ][1:5, ]
print(pca_top5_loadings_pc1[, c("variable", "PC1")], row.names = FALSE)

cat("\n── PC2 Top Loadings (by absolute magnitude) ──\n")
pca_top5_loadings_pc2 <- pca_loadings_df[order(abs(pca_loadings_df$PC2), decreasing = TRUE), ][1:5, ]
print(pca_top5_loadings_pc2[, c("variable", "PC2")], row.names = FALSE)

cat("\n── K-Means Clustering ──\n")
cat(sprintf("  Statistical optimum: k=%d (silhouette=%.4f)\n",
            kmeans_statistical_optimal_k, max(kmeans_silhouette_values)))
cat(sprintf("  Interpretive choice: k=%d (silhouette=%.4f)\n",
            kmeans_final_k, kmeans_silhouette_values[kmeans_silhouette_evaluation_df$k == kmeans_final_k]))
cat("  Cluster membership:\n")
for (cl in sort(unique(country_means_with_clusters$km_cluster))) {
  members <- country_means_with_clusters$cntry[country_means_with_clusters$km_cluster == cl]
  cat(sprintf("    Cluster %s (n=%d): %s\n",
              cl, length(members), paste(sort(members), collapse = ", ")))
}

cat("\n── Italy - Key Finding ──\n")
italy_summary_row <- country_means_with_clusters[country_means_with_clusters$cntry == "IT", ]
cat(sprintf("  K-Means cluster:       %s\n", as.character(italy_summary_row$km_cluster)))
cat(sprintf("  Hierarchical cluster:  %s\n", as.character(italy_summary_row$hc_cluster)))
cat(sprintf("  PC1 score:             %.3f\n", pca_country_scores_df[pca_country_scores_df$cntry == "IT", "PC1"]))
cat(sprintf("  PC2 score:             %.3f\n", pca_country_scores_df[pca_country_scores_df$cntry == "IT", "PC2"]))
cat(sprintf("  Mean trust (trstprl):  %.3f\n", italy_summary_row$trstprl))
cat(sprintf("  Mean restrictionism (imsmetn): %.3f\n", italy_summary_row$imsmetn))
cat(sprintf("  Mean EU enthusiasm (euftf):    %.3f\n", italy_summary_row$euftf))
cat("  Cluster peers: ES (Spain), FR (France), GB (UK), EE, IL, LT, ME, PL, PT, RS, SI\n")
cat("  Both K-Means and hierarchical agree: Italy sits in the 'Sceptical Middle'\n")
cat("  cluster - below Nordic trust but not as restrictionist as HU/SK/CY/GR.\n")

cat("\n── Cluster Method Agreement ──\n")
cat(sprintf("  Countries in agreed cluster (greedy match): %d / %d\n",
            cluster_agreement_count, total_country_count))
cat(sprintf("  Countries that switch methods: %d (IE, HR, CY, GR)\n",
            total_country_count - cluster_agreement_count))

