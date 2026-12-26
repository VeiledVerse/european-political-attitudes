# Study 2: how do 30 countries differ in their attitudes? Averages the survey per
# country, finds the main axes and groups, and tests if they hold up. Reads the
# survey in data/, writes figures/unsupervised-*.png and the "countries" part of
# reports/results.json.

source("code/common.R")
suppressPackageStartupMessages({
  library(cluster)
  library(ggrepel)
})

WORKERS <- 4
REDRAWS <- 1000  # step 5: more give steadier percentages and take longer


# ── STEP 1: Choose the questions ─────────────────────────────────────────────
# The text is the name shown in figures, and says what "more" means there. What
# the answers mean in the survey is in common.R.

items <- c(
  trstprl = "Trusts parliament",
  trstlgl = "Trusts the legal system",
  trstplc = "Trusts the police",
  trstplt = "Trusts politicians",
  trstprt = "Trusts parties",
  stfgov  = "Satisfied with government",
  stfdem  = "Satisfied with democracy",
  stfeco  = "Satisfied with economy",
  stfhlth = "Satisfied with health services",
  happy   = "Happy",
  ppltrst = "Trusts other people",
  polintr = "Interested in politics",
  sclmeet = "Meets people often",
  imsmetn = "Allow immigrants, same ethnicity",
  imdfetn = "Allow immigrants, other ethnicity",
  imbgeco = "Immigration good for economy",
  imwbcnt = "Immigrants improve the country",
  euftf   = "Wants a closer EU",
  lrscale = "Places self on the right"
)
trust <- c("trstprl", "trstlgl", "trstplc", "trstplt", "trstprt")
immigration <- c("imsmetn", "imdfetn", "imbgeco", "imwbcnt")

# Here a high answer means less of what the name says, so the figures flip the sign.
backwards <- c("imsmetn", "imdfetn", "polintr")

# Study 1's predictors besides country, and the questions behind its outcome.
predictors <- c("gndr", "agea", "eisced", "domicil", "hincfel", "pdwrk",
                "uempla", "lrscale", "polintr", "gincdif", "trstplt", "trstprl",
                "stfgov", "euftf", "ppltrst", "pplfair", "rlgblg", "rlgatnd",
                "brncntr", "netusoft")
# Step 6 asks what a country's trust explains. Comparing only people with equal
# trust would take the answer away before asking, so it leaves these out.
about_trust <- c("trstplt", "trstprl", "stfgov", "ppltrst", "pplfair")
background <- c("gndr", "agea", "eisced", "domicil", "hincfel", "pdwrk",
                "uempla", "brncntr")
target_items <- c("imsmetn", "imdfetn", "impcntr")

survey <- load_survey(unique(c(names(items), predictors, target_items)))


# ── STEP 2: One row per country ──────────────────────────────────────────────
# pspwght makes each sample match its country by age, gender, education and
# region. The unweighted averages stay, to show what the weights change.

answers <- as.matrix(survey[names(items)])
averages <- weighted_means(answers, survey$cntry, survey$pspwght)
averages_unweighted <- weighted_means(answers, survey$cntry)
countries <- rownames(averages)
stopifnot(length(countries) == 30, !anyNA(averages))


# ── STEP 3: Main axes ────────────────────────────────────────────────────────
# PCA finds the few directions along which countries differ most. Averages are
# standardised first, or the 0-10 questions would outweigh the 1-4 ones.

# prcomp's result, plus the share of variation on each axis. The sign of an axis
# is arbitrary and can flip between redraws, so it's fixed: high PC1 is low trust,
# high PC2 is closed to immigration, high PC3 is left.
pca <- function(means) {
  fit <- prcomp(means, scale. = TRUE)
  signs <- c(trstprl = -1, imsmetn = 1, lrscale = -1)
  for (axis in 1:3) {
    item <- names(signs)[axis]
    if (item %in% colnames(means) && fit$rotation[item, axis] * signs[axis] < 0) {
      fit$rotation[, axis] <- -fit$rotation[, axis]
      fit$x[, axis] <- -fit$x[, axis]
    }
  }
  fit$share <- fit$sdev^2 / sum(fit$sdev^2)
  fit
}

axes <- pca(averages)
axes_unweighted <- pca(averages_unweighted)


# ── STEP 4: Groups of countries ──────────────────────────────────────────────
# K-means on the first 3 axes, scored for 2 to 6 groups. Silhouette: how much
# closer a country is to its own group than to the next, -1 to 1. WSS: how spread
# out the groups are inside.

# K-means starts from random centres and can get stuck, so it runs from many and
# keeps the best.
groups_of <- function(axes, k, starts = 100) {
  kmeans(axes$x[, 1:3], k, nstart = starts, iter.max = 200)
}
silhouette_of <- function(axes, k, starts = 100) {
  mean(silhouette(groups_of(axes, k, starts)$cluster, dist(axes$x[, 1:3]))[, 3])
}

set.seed(SEED)
cluster_counts <- 2:6
silhouettes <- sapply(cluster_counts, silhouette_of, axes = axes)
silhouettes_unweighted <- sapply(cluster_counts, silhouette_of, axes = axes_unweighted)
wss <- sapply(cluster_counts, function(k) groups_of(axes, k)$tot.withinss)

# TRUE for the countries in the group with more trust, out of 2.
higher_trust <- function(axes, starts = 100) {
  group <- groups_of(axes, 2, starts)$cluster
  group == which.min(tapply(axes$x[, 1], group, mean))
}
high <- higher_trust(axes)
high_unweighted <- higher_trust(axes_unweighted)
fit_of_country <- silhouette(2 - high, dist(axes$x[, 1:3]))[, 3]

# A second opinion: Ward's tree joins the most similar countries step by step. It
# uses all 19 averages, so it doesn't depend on the PCA.
ward <- hclust(dist(scale(averages)), "ward.D2")
ward_unweighted <- hclust(dist(scale(averages_unweighted)), "ward.D2")
# Switzerland has the most trust on PC1, so its branch is the high one.
ward_high <- cutree(ward, 2) == cutree(ward, 2)["CH"]

# How many countries two groupings place alike. Group 1 of one can be group 2 of
# the other, so it tries every way of pairing them up.
agreement <- function(a, b, k) {
  pairing <- as.matrix(expand.grid(rep(list(1:k), k)))
  pairing <- pairing[!apply(pairing, 1, anyDuplicated), ]
  max(apply(pairing, 1, function(p) sum(p[a] == b)))
}
ward_agrees <- function(axes, tree, k) {
  agreement(groups_of(axes, k)$cluster, cutree(tree, k), k)
}


# ── STEP 5: Do the groups hold up? ───────────────────────────────────────────
# K-means returns groups even where there are none, so they get 3 tests:
#   a. Draw each country's people again and repeat steps 2 to 4.
#   b. Leave out one country at a time.
#   c. Compare with made-up countries that have no groups.

full_groups <- lapply(2:4, function(k) groups_of(axes, k)$cluster)

# TRUE if the same countries are together in both, whatever the groups' numbers.
same_groups <- function(a, b) all(outer(a, a, "==") == outer(b, b, "=="))

# Test a, the bootstrap. Many countries drew places first and then people in them.
# Neighbours are alike, so drawing single people makes the groups look steadier
# than they are. That's why it also runs with whole places (psu).
country <- survey$cntry
weight <- survey$pspwght
rows_by_country <- split(seq_along(country), country)
sampling_unit <- lapply(rows_by_country, function(rows) {
  match(survey$psu[rows], unique(survey$psu[rows]))
})

# One redraw: whether 2, 3 and 4 groups come back, which countries change side, and
# the share on PC1. Being drawn twice is the same as counting twice, so the draws
# multiply the weights and no rows are copied.
redraw <- function(by_unit) {
  times_drawn <- integer(length(country))
  for (c in names(rows_by_country)) {
    rows <- rows_by_country[[c]]
    unit <- if (by_unit) sampling_unit[[c]] else seq_along(rows)
    n <- max(unit)
    times_drawn[rows] <- tabulate(sample.int(n, replace = TRUE), n)[unit]
  }
  new_axes <- pca(weighted_means(answers, country, weight * times_drawn))
  list(
    same = sapply(1:3, function(i) {
      same_groups(groups_of(new_axes, i + 1, 50)$cluster, full_groups[[i]])
    }),
    moved = higher_trust(new_axes, 50) != high,
    share = new_axes$share[1]
  )
}

# Test b: how often 2, 3 and 4 groups survive losing a country.
without_one <- rowMeans(sapply(countries, function(out) {
  kept <- countries != out
  fewer <- pca(averages[kept, ])
  sapply(1:3, function(i) {
    same_groups(groups_of(fewer, i + 1)$cluster, full_groups[[i]][kept])
  })
}))

# Test c: 30 countries from one bell-shaped cloud with the real correlations. If
# their silhouette is often as high as the real one, the 2 groups are a cut
# through a line without a gap.
correlations <- cor(averages)
no_groups <- function() {
  cloud <- matrix(rnorm(30 * ncol(averages)), 30) %*% chol(correlations)
  colnames(cloud) <- colnames(averages)
  silhouette_of(pca(cloud), 2, 25)
}


# ── STEP 6: Does trust explain study 1's country effect? ─────────────────────
# A multilevel model gives each country its own level of restrictive views, among
# people with the same answers otherwise. As far as trust is why countries differ,
# adding a country's trust shrinks the differences between those levels.

# The same line as study 1 draws: above 2, "allow some".
survey$restrictive <- as.integer(rowMeans(survey[target_items]) > 2)
people <- na.omit(survey[c("cntry", "pspwght", "restrictive", predictors)])

# PC1 contains immigration questions, so it would partly explain views on
# immigration with themselves. This version leaves them out.
axes_no_immigration <- pca(averages[, setdiff(names(items), immigration)])
country_facts <- data.frame(
  average_trust = rowMeans(scale(averages[, trust])),  # high is more trust
  pc1 = axes$x[, 1],                                   # high is less trust
  pc1_no_immigration = axes_no_immigration$x[, 1]      # high is less trust
)

standardised <- people
standardised[predictors] <- scale(people[predictors])
standardised[names(country_facts)] <- scale(country_facts)[people$cntry, ]

# How much countries differ among people alike on `alike_on`, and how well the
# model fits, with a country fact added.
multilevel <- function(alike_on, fact = NULL) {
  formula <- reformulate(c(alike_on, fact, "(1 | cntry)"), "restrictive")
  # nAGQ = 0 is a rougher approximation than the default, 1, and much faster.
  fit <- lme4::glmer(formula, standardised, binomial, nAGQ = 0)
  list(variance = as.numeric(lme4::VarCorr(fit)$cntry),
       deviance = as.numeric(-2 * logLik(fit)))
}

# A plainer check: each country's coefficient in a logistic regression (Italy is
# 0), to compare with its trust.
country_effect <- function(w) {
  people$cntry <- relevel(factor(people$cntry), "IT")
  people$w <- w
  # quasibinomial, because binomial warns about weights that aren't whole numbers.
  fit <- glm(reformulate(c("cntry", setdiff(predictors, about_trust)), "restrictive"),
             quasibinomial, people, weights = w)
  setNames(c(cntryIT = 0, coef(fit))[paste0("cntry", countries)], countries)
}
effect <- country_effect(rep(1, nrow(people)))
effect_weighted <- country_effect(people$pspwght)

# One country can sway 30 rows, so the link is also measured without each in turn.
trust_link <- cor.test(effect, country_facts$average_trust)
r2_without_one <- sapply(seq_along(countries), function(i) {
  cor(effect[-i], country_facts$average_trust[-i])^2
})


# ── STEP 7: Run the slow parts side by side ──────────────────────────────────
# Each job sets its own seed, so results don't depend on which process runs it.

# force() fixes the arguments now. Without it, R would look them up only when the
# job runs on another process.
batch <- function(seed, by_unit) {
  force(seed); force(by_unit)
  function() {
    set.seed(seed)
    replicate(REDRAWS / 4, redraw(by_unit), simplify = FALSE)
  }
}
alike <- list(main = setdiff(predictors, about_trust), background = background,
              own_trust_too = predictors)
model_jobs <- list()
for (set in names(alike)) for (fact in c("none", names(country_facts))) {
  # bquote writes both values into the function, as in study 1.
  model_jobs[[paste(set, fact)]] <- eval(bquote(function() {
    multilevel(alike[[.(set)]], if (.(fact) != "none") .(fact))
  }))
}

jobs <- c(
  setNames(lapply(SEED + 1:4, batch, by_unit = FALSE), paste0("people", 1:4)),
  setNames(lapply(SEED + 5:8, batch, by_unit = TRUE), paste0("units", 1:4)),
  model_jobs,
  no_groups = function() { set.seed(SEED); replicate(1000, no_groups()) }
)
done <- run_side_by_side(jobs, WORKERS, needs = c(
  "SEED", "REDRAWS", "redraw", "pca", "groups_of", "higher_trust", "same_groups",
  "weighted_means", "answers", "averages", "country", "weight", "rows_by_country",
  "sampling_unit", "full_groups", "high", "no_groups", "silhouette_of",
  "silhouette", "correlations", "multilevel", "standardised", "alike"))

redraw_results <- function(kind) {
  runs <- unlist(done[paste0(kind, 1:4)], recursive = FALSE)
  list(same = rowMeans(sapply(runs, `[[`, "same")),
       moved = rowMeans(sapply(runs, `[[`, "moved")),
       share = quantile(sapply(runs, `[[`, "share"), c(0.025, 0.975), names = FALSE))
}
by_person <- redraw_results("people")
by_unit <- redraw_results("units")

# The share of the differences between countries that goes away with a country
# fact added, and the p of the likelihood-ratio test for adding it.
explained <- function(fact, set = "main") {
  before <- done[[paste(set, "none")]]
  after <- done[[paste(set, fact)]]
  list(share = 1 - after$variance / before$variance,
       p = pchisq(before$deviance - after$deviance, 1, lower.tail = FALSE))
}
bridge <- lapply(setNames(nm = names(country_facts)), explained)
bridge_own_trust_too <- lapply(setNames(nm = names(country_facts)), explained,
                               set = "own_trust_too")


# ── STEP 8: Figures ──────────────────────────────────────────────────────────
# Blue is the group with more trust, orange the other. Shape or place always says
# it too, for print and for readers who can't tell the colours apart.

HIGH <- "Higher trust"
LOW <- "Lower trust"
group_colours <- setNames(c(BLUE, ORANGE), c(HIGH, LOW))
group_shapes <- setNames(c(16, 17), c(HIGH, LOW))
places <- data.frame(code = countries, name = country_names[countries],
                     group = ifelse(high, HIGH, LOW), axes$x[, 1:3],
                     country_facts[c("average_trust", "pc1_no_immigration")], effect)

scree <- data.frame(axis = factor(1:10), share = axes$share[1:10])
save_figure("unsupervised-p1-scree", height = 3.6, plot =
  ggplot(scree, aes(axis, share)) +
  geom_col(aes(fill = axis == 1), width = 0.7, show.legend = FALSE) +
  geom_text(aes(label = percent(share, 1)), vjust = -0.5, colour = INK, size = 3.6) +
  scale_fill_manual(values = c(GREY, BLUE)) +
  scale_y_continuous(breaks = NULL, expand = expansion(c(0, 0.12))) +
  labs(title = "One axis holds more than half of the differences",
       subtitle = "Share of the variation between countries on each of the first 10 axes",
       x = "Axis (principal component)", y = NULL, caption = SOURCE) +
  theme_study() + theme(panel.grid.major = element_blank()))

turn <- ifelse(names(items) %in% backwards, -1, 1)
loadings <- data.frame(
  item = factor(rep(items, 3), rev(items)),
  axis = rep(paste0("PC", 1:3, ": ", c("trust", "immigration, EU", "left and right"),
                    " (", percent(axes$share[1:3]), ")"), each = length(items)),
  loading = c(axes$rotation[names(items), 1:3] * turn))
# The squares of an axis's loadings add up to 1, so this is the size each would
# have if all questions counted the same.
equal_share <- 1 / sqrt(length(items))
save_figure("unsupervised-p2-loadings", width = 9, height = 6, plot =
  ggplot(loadings, aes(loading, item, fill = abs(loading) > equal_share)) +
  geom_col(width = 0.65, show.legend = FALSE) +
  geom_vline(xintercept = 0, colour = MUTED, linewidth = 0.4) +
  facet_wrap(~axis) +
  scale_fill_manual(values = c(GREY, BLUE)) +
  labs(title = "Trust, satisfaction and happiness move together",
       subtitle = paste("Weight of each question on the first 3 axes. Blue: above",
                        formatC(equal_share, 2, format = "f"),
                        "either way, more than an equal share"),
       x = "Loading", y = NULL, caption = SOURCE) +
  theme_study() + theme(panel.grid.major.y = element_blank(),
                        panel.spacing.x = unit(0.8, "cm")))

save_figure("unsupervised-p3-countries", width = 9, height = 6.5, plot =
  ggplot(places, aes(PC1, PC2, colour = group, shape = group)) +
  geom_hline(yintercept = 0, colour = GREY, linewidth = 0.4) +
  geom_vline(xintercept = 0, colour = GREY, linewidth = 0.4) +
  geom_point(size = 2.8) +
  # Poland sits right beside Italy and Israel, so its label starts higher up.
  geom_text_repel(aes(label = name), size = 3.5, colour = INK, seed = SEED,
                  nudge_y = ifelse(places$code == "PL", 0.9, 0),
                  max.overlaps = Inf, min.segment.length = 0.3, force = 3,
                  segment.colour = GREY, box.padding = 0.4, point.padding = 0.35) +
  scale_colour_manual(values = group_colours) +
  scale_shape_manual(values = group_shapes) +
  labs(title = "Countries spread along one line of trust, with no gap between the groups",
       subtitle = "Each country's place on the first 2 axes, and its group when split in 2",
       x = paste0("PC1, ", percent(axes$share[1]), " of the variation (right: less trust)"),
       y = paste0("PC2, ", percent(axes$share[2]), " (up: less open to immigration and the EU)"),
       caption = SOURCE) +
  theme_study())

measures <- c("How well countries fit their group (silhouette)",
              "How often the same groups come back")
# From the redraws of whole places: single people would look steadier than they are.
checks <- data.frame(
  k = c(cluster_counts, 2:4),
  value = c(silhouettes, by_unit$same),
  label = c(formatC(silhouettes, 2, format = "f"), percent(by_unit$same, 1)),
  measure = factor(rep(measures, c(5, 3)), measures))
save_figure("unsupervised-p4-how-many-groups", width = 9, height = 4, plot =
  ggplot(checks, aes(factor(k), value, fill = k == 2)) +
  geom_col(width = 0.65, show.legend = FALSE) +
  geom_text(aes(label = label), vjust = -0.5, size = 3.6, colour = INK) +
  facet_wrap(~measure, scales = "free_x") +
  scale_fill_manual(values = c(GREY, BLUE)) +
  scale_y_continuous(limits = c(0, 1), breaks = NULL, expand = expansion(0)) +
  labs(title = "2 groups come back when people are drawn again; 3 or 4 rarely do",
       subtitle = paste("Left: 1 is a perfect fit, 0 is no better than the next group. Right: out of",
                        format(REDRAWS, big.mark = ","), "redraws"),
       x = "Number of groups", y = NULL, caption = SOURCE) +
  theme_study() + theme(panel.grid.major = element_blank()))

# The tree as line segments, 3 for each join. In `group`, 1 and 2 are the 2
# groups and 0 is a join of both.
tree_lines <- function(tree, group) {
  place <- order(tree$order)
  joins <- matrix(0, nrow(tree$merge), 3)
  # Position, height and group of one end of a join. hclust writes a country as a
  # negative number and an earlier join as a positive one.
  end_of <- function(node) {
    if (node < 0) c(place[-node], 0, group[-node]) else joins[node, ]
  }
  lines <- NULL
  for (i in seq_len(nrow(tree$merge))) {
    a <- end_of(tree$merge[i, 1])
    b <- end_of(tree$merge[i, 2])
    height <- tree$height[i]
    joined <- if (a[3] == b[3]) a[3] else 0
    joins[i, ] <- c((a[1] + b[1]) / 2, height, joined)
    lines <- rbind(lines, data.frame(
      x = c(a[2], b[2], height), xend = height,
      y = c(a[1], b[1], a[1]), yend = c(a[1], b[1], b[1]),
      group = c(a[3], b[3], joined)))
  }
  lines
}
branches <- tree_lines(ward, 2 - ward_high)
branches$group <- c("Both", HIGH, LOW)[branches$group + 1]
tree_labels <- branches[branches$xend == max(ward$height) & branches$group != "Both", ]
save_figure("unsupervised-p5-tree", height = 6, plot =
  ggplot(branches) +
  geom_segment(aes(x, y, xend = xend, yend = yend, colour = group), linewidth = 0.5) +
  geom_text(data = tree_labels, aes((x + xend) / 2, y, label = group, colour = group),
            fontface = "bold", size = 4, vjust = -0.7) +
  scale_colour_manual(values = c(group_colours, Both = MUTED), guide = "none") +
  scale_x_continuous(expand = expansion(c(0, 0.03))) +
  scale_y_continuous(breaks = 1:30, labels = country_names[countries[ward$order]],
                     expand = expansion(add = 0.7)) +
  labs(title = "A second method finds almost the same split",
       subtitle = paste("The further right 2 branches join, the more they differ. Not in its k-means group:",
                        toString(country_names[countries[ward_high != high]])),
       x = "Distance at which branches join (Ward)", y = NULL, caption = SOURCE) +
  theme_study() + theme(panel.grid.major.y = element_blank(),
                        axis.text.y = element_text(colour = INK)))

z <- sweep(scale(averages), 2, turn, "*")
profile <- data.frame(
  item = factor(rep(items, each = 30), rev(items)),
  country = factor(rep(country_names[countries], ncol(z)),
                   country_names[countries[order(axes$x[, 1])]]),
  group = rep(places$group, ncol(z)), z = c(z))
save_figure("unsupervised-p6-profiles", width = 10, height = 6.5, plot =
  # Colours stop at 2 standard deviations, or a few extremes would wash out the rest.
  ggplot(profile, aes(country, item, fill = pmax(pmin(z, 2), -2))) +
  geom_tile(colour = "white", linewidth = 0.4) +
  facet_grid(~group, scales = "free_x", space = "free_x") +
  scale_fill_gradient2(low = ORANGE, mid = "#f0f0f0", high = BLUE, limits = c(-2, 2),
                       breaks = c(-2, 0, 2),
                       labels = c("2 SD less", "average", "2 SD more")) +
  labs(title = "Trust and satisfaction fade together; views on the EU don't follow",
       subtitle = "Blue: more of what the row says than the average country. Orange: less.",
       x = "Countries, from most trust (left) to least", y = NULL, caption = SOURCE) +
  theme_study() +
  theme(axis.text.x = element_text(angle = 45, hjust = 1, colour = INK),
        axis.text.y = element_text(colour = INK), panel.grid.major = element_blank(),
        legend.key.width = unit(1.6, "cm"), legend.key.height = unit(0.3, "cm")))

panel <- function(name, b) {
  p <- if (b$p < 0.001) "p < 0.001" else paste("p =", formatC(b$p, 3, format = "f"))
  paste0(name, "\nexplains ", percent(b$share), " of the gaps between countries (", p, ")")
}
panels <- c(panel("Average trust in 5 institutions", bridge$average_trust),
            panel("PC1 without immigration, turned round", bridge$pc1_no_immigration))
bridge_data <- rbind(
  data.frame(places, trust = scale(places$average_trust), panel = panels[1]),
  data.frame(places, trust = -scale(places$pc1_no_immigration), panel = panels[2]))
bridge_data$panel <- factor(bridge_data$panel, panels)
save_figure("unsupervised-p7-trust-and-immigration", width = 10, height = 5.5, plot =
  ggplot(bridge_data, aes(trust, effect)) +
  geom_smooth(method = "lm", formula = y ~ x, colour = MUTED, fill = FAINT, linewidth = 0.5) +
  geom_point(aes(colour = group, shape = group), size = 2.4) +
  geom_text_repel(aes(label = code), size = 3.2, colour = INK, seed = SEED,
                  max.overlaps = Inf, segment.colour = GREY, box.padding = 0.3,
                  min.segment.length = 0.2) +
  facet_wrap(~panel) +
  scale_colour_manual(values = group_colours) +
  scale_shape_manual(values = group_shapes) +
  labs(title = "Trust explains some of why countries differ on immigration, not most",
       subtitle = "Up: more restrictive than Italy (0), among people alike on 15 answers, none about trust",
       x = "Trust, in standard deviations (right: more)",
       y = "Country effect (log-odds)", caption = SOURCE) +
  theme_study())


# ── STEP 9: Save what the report quotes ──────────────────────────────────────
# Averages use weights unless a name says "unweighted".

restrictive_share <- weighted_means(survey["restrictive"], country, weight)[, 1]
names_of <- function(codes) unname(country_names[codes])
loading_table <- function(axes) {
  data.frame(item = names(items), axes$rotation[names(items), 1:3])
}
lowest_eu <- function(averages) names_of(names(sort(averages[, "euftf"]))[1:3])

plain_link <- cor.test(country_facts$average_trust, restrictive_share)

save_results("countries", list(
  people = nrow(survey),
  countries = length(countries),
  questions = length(items),
  columns_in_file = attr(survey, "columns_in_file"),
  largest_missing_share = max(colMeans(is.na(answers))),
  largest_missing_question = names(which.max(colMeans(is.na(answers)))),
  interview_days = substr(range(survey$inwds[nzchar(survey$inwds)], na.rm = TRUE), 1, 10),
  countries_with_clusters = sum(sapply(sampling_unit, max) < lengths(rows_by_country)),
  weight_range = range(weight),
  variance_percent = 100 * axes$share[1:3],
  variance_percent_unweighted = 100 * axes_unweighted$share[1:3],
  variance_percent_pc1_interval = 100 * by_unit$share,
  eigenvalues = axes$sdev[1:4]^2,
  loadings = loading_table(axes),
  loadings_unweighted = loading_table(axes_unweighted),
  scores = data.frame(code = countries, country = names_of(countries),
                      group = places$group, axes$x[, 1:3],
                      silhouette = fit_of_country,
                      changes_side = by_person$moved,
                      changes_side_by_sampling_unit = by_unit$moved,
                      average_trust = country_facts$average_trust,
                      restrictive_share = restrictive_share,
                      country_effect = effect),
  scores_unweighted = data.frame(code = countries, axes_unweighted$x[, 1:3]),
  averages = data.frame(code = countries, averages),
  averages_unweighted = data.frame(code = countries, averages_unweighted),
  same_2_groups_on_2_axes = same_groups(kmeans(axes$x[, 1:2], 2, nstart = 100)$cluster, high),
  higher_trust_group = names_of(countries[high]),
  same_2_groups_unweighted = all(high == high_unweighted),
  groups = data.frame(k = cluster_counts, silhouette = silhouettes,
                      silhouette_unweighted = silhouettes_unweighted, wss = wss),
  stability = data.frame(k = 2:4, same_when_redrawn = by_person$same,
                         same_when_redrawn_by_sampling_unit = by_unit$same,
                         same_without_one_country = without_one),
  redraws = REDRAWS,
  no_groups_test = list(
    draws = length(done$no_groups),
    typical_silhouette = median(done$no_groups),
    share_as_high_as_real = mean(done$no_groups >= silhouettes[1])),
  ward_agreement = list(
    k2 = ward_agrees(axes, ward, 2),
    k4 = ward_agrees(axes, ward, 4),
    k2_unweighted = ward_agrees(axes_unweighted, ward_unweighted, 2),
    k4_unweighted = ward_agrees(axes_unweighted, ward_unweighted, 4),
    k2_differs = names_of(countries[ward_high != high]),
    last_2_joins = tail(ward$height, 2)),
  lowest_eu_support = lowest_eu(averages),
  lowest_eu_support_unweighted = lowest_eu(averages_unweighted),
  # Trust against the plain shares, before people's own answers are counted.
  trust_and_plain_share = list(r2 = unname(plain_link$estimate)^2,
                               p = plain_link$p.value),
  bridge = c(
    list(people = nrow(people),
         alike_on = length(alike$main),
         between_country_share = done[["main none"]]$variance /
           (done[["main none"]]$variance + pi^2 / 3),
         link = list(r = unname(trust_link$estimate), interval = trust_link$conf.int[1:2],
                     p = trust_link$p.value, r2_without_one = range(r2_without_one),
                     lowest_without = countries[which.min(r2_without_one)],
                     highest_without = countries[which.max(r2_without_one)]),
         background_only = explained("average_trust", "background"),
         own_trust_too = bridge_own_trust_too,
         pc1_correlation_without_immigration =
           cor(axes$x[, 1], axes_no_immigration$x[, 1])),
    lapply(setNames(nm = names(bridge)), function(fact) list(
      explained_percent = 100 * bridge[[fact]]$share,
      p = bridge[[fact]]$p,
      r2_with_country_effect = cor(effect, country_facts[[fact]])^2,
      r2_with_country_effect_weighted = cor(effect_weighted, country_facts[[fact]])^2)))
))
