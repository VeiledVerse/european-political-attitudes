# Study 1: who wants fewer immigrants? Four models predict it from 21 answers,
# then a test shows what country alone can do. Reads the survey in data/, writes
# figures/supervised-*.png and the "people" part of reports/results.json.

source("code/common.R")


# ── STEP 1: The questions ─────────────────────────────────────────────────────
# The 21 predictors, with the names the figures use. What their answers mean is
# in common.R.

question_names <- c(
  cntry = "Country", gndr = "Gender", agea = "Age", eisced = "Education",
  domicil = "City or countryside", hincfel = "Coping on income",
  pdwrk = "In paid work", uempla = "Unemployed", lrscale = "Left-right position",
  polintr = "Interest in politics", gincdif = "View on income gaps",
  trstplt = "Trust in politicians", trstprl = "Trust in parliament",
  stfgov = "Satisfied with government", euftf = "View on EU unification",
  ppltrst = "People can be trusted", pplfair = "People are fair",
  rlgblg = "Belongs to a religion", rlgatnd = "Attends services",
  brncntr = "Born in the country", netusoft = "Internet use"
)
predictors <- names(question_names)
personal   <- setdiff(predictors, "cntry")

# How many immigrants to allow. High is restrictive.
target_items <- c("imsmetn", "imdfetn", "impcntr")
# What immigrants do to the country. High is friendly.
second_items <- c("imbgeco", "imueclt", "imwbcnt")


# ── STEP 2: The people ────────────────────────────────────────────────────────
# The rates in step 3 use everyone who answered the three target questions. The
# models also need all 21 predictors, so they see fewer people.

survey <- load_survey(c(personal, target_items, second_items))
stopifnot(nrow(survey) == 50116, n_distinct(survey$cntry) == 30)

# The first level is the one a regression compares the others with: Italy, near
# the middle of the 30 countries.
survey$cntry <- relevel(factor(survey$cntry), ref = "IT")
for (v in c("gndr", "rlgblg", "brncntr", "pdwrk", "uempla")) {
  survey[[v]] <- factor(survey[[v]])
}

# Restrictive: the average of the three answers is above the median. Many people
# sit exactly on the median, "allow some", and count as open.
score <- rowMeans(survey[target_items])
survey$restrictive <- as.numeric(score > median(score, na.rm = TRUE))

answered <- survey[!is.na(survey$restrictive), ]
complete <- survey[complete.cases(survey[c(predictors, "restrictive")]), ]

# 80% to learn from, 20% to be scored on. Drawn within each class, so both have
# the same share of restrictive people.
set.seed(SEED)
in_train <- caret::createDataPartition(factor(complete$restrictive), p = 0.8,
                                       list = FALSE)
train <- complete[in_train, ]
test  <- complete[-in_train, ]


# ── STEP 3: Who said what ─────────────────────────────────────────────────────
# Rates per country use pspwght. Rates per answer mix all countries, so they use
# anweight, or Iceland would count nearly half as much as Spain.

rate <- function(data, group, weight = rep(1, nrow(data))) {
  weighted_means(data["restrictive"], as.character(group), weight)[, 1]
}

by_country <- data.frame(
  weighted   = rate(answered, answered$cntry, answered$pspwght),
  unweighted = rate(answered, answered$cntry),
  in_models  = rate(complete, complete$cntry),
  answered   = as.vector(table(as.character(answered$cntry))),
  kept       = as.vector(table(as.character(complete$cntry)) / table(as.character(survey$cntry)))
)
by_country <- data.frame(code = rownames(by_country),
                         country = country_names[rownames(by_country)], by_country)
by_country <- arrange(by_country, weighted)

# The same rates with the line halfway between "some" and "a few", to see how
# much hangs on where it's drawn.
has_score <- !is.na(score)
higher_line <- weighted_means(data.frame(above = as.numeric(score[has_score] > 2.5)),
                              as.character(survey$cntry[has_score]),
                              survey$pspwght[has_score])[, 1]

by_answer <- function(question) {
  # "%02d" keeps the answers in order: as text, "10" sorts before "2".
  d <- answered[!is.na(answered[[question]]), ]
  data.frame(answer = sort(unique(d[[question]])),
             population = rate(d, sprintf("%02d", d[[question]]), d$anweight),
             unweighted = rate(d, sprintf("%02d", d[[question]])),
             people = as.vector(table(d[[question]])))
}
by_education <- by_answer("eisced")
by_leftright <- by_answer("lrscale")

# Cronbach's alpha: whether the three target questions measure one thing, from 0
# (nothing in common) to 1 (they always move together).
alpha <- local({
  v <- var(answered[target_items])
  3 / 2 * (1 - sum(diag(v)) / sum(v))
})


# ── STEP 4: Tools for the models ──────────────────────────────────────────────

# AUC, the area under the ROC curve: how often a random restrictive person gets a
# higher chance `p` than a random open one. 0.5 is a coin flip. pROC has no
# weights; here people are picked in proportion to theirs. Ties count half.
auc <- function(y, p, w = rep(1, length(y))) {
  by_p <- rowsum(cbind(open = w * (1 - y), restrictive = w * y), p, reorder = TRUE)
  below <- cumsum(by_p[, "open"]) - by_p[, "open"] / 2
  sum(by_p[, "restrictive"] * below) / sum(by_p[, "open"]) / sum(by_p[, "restrictive"])
}

# quasibinomial gives the same coefficients as binomial, without its warning about
# weights that aren't whole numbers.
logistic <- function(questions, data, w = rep(1, nrow(data))) {
  data$w <- w / mean(w)
  glm(reformulate(questions, "restrictive"), quasibinomial, data, weights = w,
      model = FALSE)
}

boost <- function(data, trees, folds = 0) {
  gbm::gbm(restrictive ~ ., data = data, distribution = "bernoulli",
           n.trees = trees,
           interaction.depth = 4,  # questions one tree can combine
           shrinkage = 0.05,       # how much each tree adds: lower needs more trees
           n.minobsinnode = 20,    # fewest people in a leaf, against noise
           cv.folds = folds,
           n.cores = if (folds > 1) 3 else 1)
}

# Boosting that picks how many of 1,000 trees to keep, by 5-fold cross-validation
# inside the training set. gbm starts R processes for that and draws their port
# at random. Two fits with the same seed would draw the same port and fail, so
# each passes its own.
fit_boosting <- function(train, test, port) {
  parallel:::setDefaultClusterOptions(port = port)
  set.seed(SEED)
  model <- boost(train, 1000, folds = 5)
  trees <- gbm::gbm.perf(model, method = "cv", plot.it = FALSE)
  influence <- summary(model, n.trees = trees, plotit = FALSE)
  list(trees = trees,
       predicted = predict(model, test, n.trees = trees, type = "response"),
       influence = setNames(influence$rel.inf / 100, influence$var))
}


# ── STEP 5: The country test ──────────────────────────────────────────────────
# Does someone's country alone predict better than their age, education and
# left-right position together? The answer depends on who counts how much, so
# ten-fold cross-validation runs with three sets of weights.

contest <- complete.cases(survey[c("restrictive", "agea", "eisced", "lrscale")])
contest <- survey[contest, c("cntry", "restrictive", "agea", "eisced", "lrscale",
                             "pspwght", "anweight")]
set.seed(SEED)
contest$fold <- ave(seq_len(nrow(contest)), contest$cntry, FUN = function(i) {
  sample(rep(1:10, length.out = length(i)))
})
contest_weights <- list(
  person     = rep(1, nrow(contest)),
  country    = contest$pspwght / ave(contest$pspwght, contest$cntry, FUN = sum),
  population = contest$anweight
)
contest_models <- list(
  country = restrictive ~ cntry,
  three   = restrictive ~ agea + eisced + lrscale,
  # The three at their best: curves in place of lines, and each may work
  # differently depending on the other two.
  three_curved = restrictive ~ splines::ns(agea, 4) * factor(eisced) +
    factor(lrscale) * splines::ns(agea, 2) + factor(lrscale):eisced
)

# The AUC of each contest model, and 95% intervals for country's lead.
country_test <- function(weighting) {
  contest$w <- contest_weights[[weighting]] / mean(contest_weights[[weighting]])
  predicted <- sapply(contest_models, function(formula) {
    p <- numeric(nrow(contest))
    for (k in 1:10) {
      held_out <- contest$fold == k
      fit <- glm(formula, quasibinomial, contest[!held_out, ], weights = w,
                 model = FALSE)
      p[held_out] <- predict(fit, contest[held_out, ], type = "response")
    }
    p
  })
  score <- function(i) {
    apply(predicted[i, ], 2, function(p) auc(contest$restrictive[i], p, contest$w[i]))
  }
  # Two kinds of luck: drawing other people in the same countries, and drawing
  # other countries. With only 30 countries, the second is much larger.
  rows <- split(seq_len(nrow(contest)), contest$cntry)
  gap <- function(s) s["country"] - s[c("three", "three_curved")]
  set.seed(SEED)
  other_people <- replicate(200, gap(score(unlist(lapply(rows, sample, replace = TRUE)))))
  other_countries <- replicate(200, gap(score(unlist(sample(rows, replace = TRUE)))))
  interval <- function(x, which) unname(quantile(x[which, ], c(0.025, 0.975)))
  c(as.list(score(seq_len(nrow(contest)))),
    list(gap_other_people = interval(other_people, "three"),
         gap_other_countries = interval(other_countries, "three"),
         gap_curved_other_people = interval(other_people, "three_curved"),
         gap_curved_other_countries = interval(other_countries, "three_curved")))
}


# ── STEP 6: Fit everything ────────────────────────────────────────────────────
# The slow models don't need each other, so they run side by side.

model_columns <- c(predictors, "restrictive")

# A second target, to see if the result hangs on the wording of the first. High
# is friendly here, so restrictive means below the median.
second_score <- rowMeans(survey[second_items])
second <- survey[complete.cases(survey[c(predictors, second_items)]), predictors]
second$restrictive <- local({
  s <- second_score[as.integer(rownames(second))]
  as.numeric(s < median(s))
})
set.seed(SEED)
second_in_train <- caret::createDataPartition(factor(second$restrictive), p = 0.8,
                                              list = FALSE)

set.seed(SEED)
folds <- caret::createFolds(factor(complete$restrictive), k = 10)

jobs <- list(
  boosting = function() fit_boosting(train[model_columns], test, port = 12001),
  second_target = function() {
    fit_boosting(second[second_in_train, ], second[-second_in_train, ], port = 12002)
  },
  forest = function() {
    data <- transform(train[model_columns], restrictive = factor(restrictive))
    set.seed(SEED)
    model <- randomForest::randomForest(restrictive ~ ., data, ntree = 500,
                                        importance = TRUE)
    list(predicted = predict(model, test, type = "prob")[, "1"],
         accuracy_lost = randomForest::importance(model, type = 1, scale = FALSE)[, 1])
  }
)
# The same boosting model on ten other splits. The main model decides how many
# trees to use and runs at the same time, so each split keeps its predictions
# for every number of trees.
for (k in names(folds)) {
  # bquote writes the value of k into the function. Without it, every job would
  # look k up when it runs and find the last one.
  jobs[[k]] <- eval(bquote(function() {
    held_out <- folds[[.(k)]]
    set.seed(SEED)
    model <- boost(complete[-held_out, model_columns], 1000)
    predict(model, complete[held_out, ], n.trees = 1:1000)
  }))
}
for (weighting in names(contest_weights)) {
  jobs[[paste0("test_", weighting)]] <- eval(bquote(function() country_test(.(weighting))))
}
# How much AUC drops when one question is left out: what it adds that the other
# 20 can't replace.
jobs$left_out <- function() {
  sapply(list(person = "none", population = "anweight"), function(weight) {
    w <- function(d) if (weight == "none") rep(1, nrow(d)) else d[[weight]]
    score <- function(questions) {
      auc(test$restrictive, predict(logistic(questions, train, w(train)), test), w(test))
    }
    all <- score(predictors)
    c(all = all, sapply(predictors, function(q) all - score(setdiff(predictors, q))))
  })
}
# Logistic regression that knows how people were drawn. An ordinary one takes
# them for independent, and its errors come out too small.
jobs$coefficients <- function() {
  # A stratum with one cluster has no spread of its own: compare it with the
  # average of all strata.
  options(survey.lonely.psu = "adjust")
  design <- survey::svydesign(ids = ~paste(cntry, psu), strata = ~paste(cntry, stratum),
                              weights = ~pspwght, data = complete, nest = TRUE)
  fit <- survey::svyglm(reformulate(predictors, "restrictive"), design,
                        family = quasibinomial)
  table <- coef(summary(fit))
  # "Unemployed" and "in paid work" are separate questions, so each is compared
  # with pensioners, students and others. This compares them with each other.
  against_work <- survey::svycontrast(fit, c(uempla1 = 1, pdwrk1 = -1))
  list(table = data.frame(term = rownames(table), estimate = table[, 1],
                          error = table[, 2], p = table[, 4], row.names = NULL),
       unemployed_against_work = list(estimate = unname(coef(against_work)),
                                      error = unname(survey::SE(against_work)[1])))
}

done <- run_side_by_side(jobs, workers = 7, needs = c(
  "SEED", "survey", "complete", "train", "test", "second", "second_in_train",
  "folds", "predictors", "model_columns", "contest", "contest_weights",
  "contest_models", "auc", "logistic", "boost", "fit_boosting", "country_test"
))

personal_fit <- logistic(personal, train)
full_fit     <- logistic(predictors, train)
lda_fit      <- MASS::lda(reformulate(predictors, "restrictive"), train)


# ── STEP 7: Results ───────────────────────────────────────────────────────────
# Every number the report, the slides and the readme quote.

predicted <- list(
  "Logistic, without country" = predict(personal_fit, test, type = "response"),
  "Logistic, with country"    = predict(full_fit, test, type = "response"),
  "Linear discriminant"       = predict(lda_fit, test)$posterior[, "1"],
  "Random forest"             = done$forest$predicted,
  "Gradient boosting"         = done$boosting$predicted
)
curves <- lapply(predicted, function(p) pROC::roc(test$restrictive, p, quiet = TRUE))

models <- bind_rows(lapply(names(predicted), function(name) {
  p <- predicted[[name]]
  range <- as.numeric(pROC::ci.auc(curves[[name]]))
  data.frame(model = name, auc = range[2], low = range[1], high = range[3],
             accuracy = mean((p > 0.5) == test$restrictive),
             auc_population = auc(test$restrictive, p, test$anweight))
}))

compare <- function(a, b) {
  t <- pROC::roc.test(curves[[a]], curves[[b]], paired = TRUE)
  list(gap = unname(t$estimate[1] - t$estimate[2]), interval = as.numeric(t$conf.int),
       p = t$p.value)
}

trees <- done$boosting$trees
fold_auc <- sapply(names(folds), function(k) {
  auc(complete$restrictive[folds[[k]]], done[[k]][, trees])
})
# The standard error of the mean. The spread of single folds is about 3 times
# as wide and says how lucky one split can be.
fold_error <- sd(fold_auc) / sqrt(10)

on_test <- function(questions, weight = NULL) {
  w <- function(d) if (is.null(weight)) rep(1, nrow(d)) else d[[weight]]
  auc(test$restrictive, predict(logistic(questions, train, w(train)), test), w(test))
}

importance <- data.frame(
  question = predictors, name = question_names[predictors],
  forest = done$forest$accuracy_lost[predictors],
  boosting = done$boosting$influence[predictors],
  left_out = done$left_out[predictors, "person"],
  left_out_population = done$left_out[predictors, "population"],
  second_target = done$second_target$influence[predictors]
)
importance <- arrange(importance, desc(boosting))

second_test <- second[-second_in_train, ]
started <- sort(survey$inwds[!is.na(survey$inwds) & nzchar(survey$inwds)])

save_results("people", list(
  data = list(
    people = nrow(survey), countries = nlevels(survey$cntry),
    columns = attr(survey, "columns_in_file"), predictors = length(predictors),
    first_interview = substr(started[1], 1, 10),
    last_interview = substr(tail(started, 1), 1, 10),
    by_video = sum(survey$mode == 2, na.rm = TRUE),
    answered = nrow(answered), complete = nrow(complete),
    train = nrow(train), test = nrow(test),
    clusters = n_distinct(paste(complete$cntry, complete$psu)),
    alpha = alpha, median_score = median(score, na.rm = TRUE),
    exactly_median = mean(score == 2, na.rm = TRUE),
    restrictive_dropped = mean(answered$restrictive[!rownames(answered) %in% rownames(complete)])
  ),
  restrictive = list(
    complete = mean(complete$restrictive), answered = mean(answered$restrictive),
    population = weighted.mean(answered$restrictive, answered$anweight)
  ),
  missing = as.list(sort(colMeans(is.na(survey[c(personal, "restrictive")])), decreasing = TRUE)),
  by_country = by_country, by_education = by_education, by_leftright = by_leftright,
  models = models,
  country_gain = compare("Logistic, with country", "Logistic, without country"),
  boosting_lead = compare("Gradient boosting", "Random forest"),
  boosting_trees = trees,
  population_model = list(with_country = done$left_out["all", "population"],
                          without_country = done$left_out["all", "population"] -
                            done$left_out["cntry", "population"]),
  country_only = on_test("cntry"),
  cross_validation = list(mean = mean(fold_auc), sd = sd(fold_auc),
                          interval = mean(fold_auc) + qt(c(0.025, 0.975), 9) * fold_error,
                          folds = unname(fold_auc)),
  importance = importance,
  country_test = c(list(people = nrow(contest)),
                   setNames(done[paste0("test_", names(contest_weights))], names(contest_weights))),
  coefficients = done$coefficients$table,
  unemployed_against_work = done$coefficients$unemployed_against_work,
  higher_line = list(line = 2.5, sweden = higher_line[["SE"]], hungary = higher_line[["HU"]],
                     rank_correlation = cor(higher_line[by_country$code], by_country$weighted,
                                            method = "spearman")),
  second_target = list(auc = auc(second_test$restrictive, done$second_target$predicted),
                       people = nrow(second), trees = done$second_target$trees)
))


# ── STEP 8: Figures ───────────────────────────────────────────────────────────

no_vertical   <- theme(panel.grid.major.x = element_blank())
no_horizontal <- theme(panel.grid.major.y = element_blank())
from_zero <- function(top = 0.08) expansion(mult = c(0, top))

p1 <- ggplot(by_country, aes(y = reorder(country, weighted))) +
  geom_col(aes(x = weighted), fill = BLUE, width = 0.68) +
  geom_point(aes(x = unweighted, shape = "Without weights"), size = 2, stroke = 0.8,
             fill = "white", colour = INK) +
  geom_text(aes(x = pmax(weighted, unweighted), label = percent(weighted)),
            hjust = -0.45, size = 3.2, colour = INK) +
  scale_shape_manual(values = 21) +
  scale_x_continuous(labels = percent, limits = c(0, 1), expand = from_zero(0)) +
  labs(title = "From 15% in Sweden to 90% in Hungary",
       subtitle = "Share of people with a restrictive view on immigration",
       x = NULL, y = NULL,
       caption = paste0(SOURCE, ". Bars are weighted to match each country's population.")) +
  theme_study() + no_horizontal
save_figure("supervised-p1-country-rates", p1, height = 6.4)

education_names <- c("Less than\nlower secondary", "Lower\nsecondary",
                     "Upper secondary,\nno university entry", "Upper secondary,\nuniversity entry",
                     "Vocational,\nafter secondary", "Bachelor's", "Master's\nor higher")
p2 <- ggplot(by_education, aes(factor(answer, labels = education_names), population)) +
  geom_col(fill = BLUE, width = 0.68) +
  geom_text(aes(label = percent(population)), vjust = -0.6, size = 3.4, colour = INK) +
  scale_y_continuous(labels = percent, limits = c(0, 0.65), expand = from_zero(0)) +
  labs(title = "More education, fewer restrictive views, with one bump",
       subtitle = "Share with a restrictive view, by highest level of education",
       x = NULL, y = NULL, caption = paste0(SOURCE, ". Weighted by population.")) +
  theme_study() + no_vertical + theme(axis.text.x = element_text(size = 8.5))
save_figure("supervised-p2-education-rates", p2, height = 4)

p3 <- ggplot(by_leftright, aes(answer, population)) +
  geom_col(fill = BLUE, width = 0.68) +
  geom_text(aes(label = percent(population)), vjust = -0.6, size = 3.4, colour = INK) +
  scale_x_continuous(breaks = 0:10, labels = c("0\nleft", 1:4, "5\ncentre", 6:9, "10\nright")) +
  scale_y_continuous(labels = percent, limits = c(0, 0.75), expand = from_zero(0)) +
  labs(title = "The further right, the more restrictive",
       subtitle = "Share with a restrictive view, by where people put themselves from left to right",
       x = NULL, y = NULL, caption = paste0(SOURCE, ". Weighted by population.")) +
  theme_study() + no_vertical
save_figure("supervised-p3-leftright-rates", p3, height = 4)

p4 <- ggplot(by_country, aes(kept, reorder(country, kept))) +
  geom_col(fill = BLUE, width = 0.68) +
  geom_text(aes(label = percent(kept)), hjust = -0.25, size = 3.2, colour = INK) +
  scale_x_continuous(labels = percent, limits = c(0, 1), expand = from_zero(0)) +
  labs(title = "The models see 91% of Finland and 41% of Ukraine",
       subtitle = "Share of people who answered every question the models use",
       x = NULL, y = NULL, caption = SOURCE) +
  theme_study() + no_horizontal
save_figure("supervised-p4-answered-everything", p4, height = 6.4)

roc_points <- bind_rows(lapply(names(curves)[1:2], function(name) {
  data.frame(model = sub("Logistic, w", "W", name),
             fpr = 1 - curves[[name]]$specificities, tpr = curves[[name]]$sensitivities)
}))
p5 <- ggplot(arrange(roc_points, fpr, tpr), aes(fpr, tpr, colour = model)) +
  geom_abline(colour = GREY, linetype = "dashed") +
  geom_line(linewidth = 0.9) +
  annotate("text", x = c(0.21, 0.42), y = c(0.8, 0.55), hjust = c(1, 0), size = 3.8,
           colour = INK, label = paste0(c("With country\n", "Without country\n"),
                                        "AUC ", formatC(models$auc[2:1], 3, format = "f"))) +
  scale_colour_manual(values = c("With country" = ORANGE, "Without country" = BLUE), guide = "none") +
  scale_x_continuous(labels = percent, expand = c(0, 0)) +
  scale_y_continuous(labels = percent, expand = c(0, 0)) +
  coord_equal(clip = "off") +
  labs(title = "Knowing the country helps at every threshold",
       subtitle = "Logistic regression on people the model hasn't seen",
       x = "Open people wrongly called restrictive", y = "Restrictive people found",
       caption = SOURCE) +
  theme_study()
save_figure("supervised-p5-roc-country", p5, width = 6, height = 6.4)

measures <- c(forest = "Random forest:\naccuracy lost when shuffled",
              boosting = "Boosting:\nshare of the work",
              left_out = "Logistic:\nAUC lost when left out")
bars <- bind_rows(lapply(names(measures), function(m) {
  v <- importance[[m]]
  data.frame(name = importance$name, measure = measures[[m]], value = v / max(v),
             label = if (m == "left_out") sub("-0.000", "0.000", formatC(v, 3, format = "f"), fixed = TRUE)
                     else percent(v, 1))
}))
bars$measure <- factor(bars$measure, measures)
order_shown <- names(sort(tapply(bars$value, bars$name, mean)))
p6 <- ggplot(bars, aes(pmax(value, 0), factor(name, order_shown), fill = name == "Country")) +
  geom_col(width = 0.68) +
  geom_text(aes(label = label), hjust = -0.15, size = 2.9, colour = INK) +
  facet_wrap(~measure) +
  scale_fill_manual(values = c(BLUE, ORANGE), guide = "none") +
  scale_x_continuous(expand = from_zero(0.28), breaks = NULL) +
  labs(title = "Country comes first, whichever way you ask",
       subtitle = "Three measures of how much each question matters. Bars compare within a panel only.",
       x = NULL, y = NULL, caption = SOURCE) +
  theme_study() + no_horizontal
save_figure("supervised-p6-importance", p6, width = 9, height = 6.4)

test_points <- bind_rows(lapply(names(contest_weights), function(k) {
  t <- done[[paste0("test_", k)]]
  data.frame(who = k, what = c("Country alone", "Age, education and left-right"),
             auc = c(t$country, t$three_curved))
}))
test_points$who <- factor(test_points$who, rev(names(contest_weights)),
                          rev(c("Every person\ncounts the same", "Every country\ncounts the same",
                                "Every country counts\nby its population")))
p7 <- ggplot(test_points, aes(auc, who)) +
  geom_line(aes(group = who), colour = GREY, linewidth = 1) +
  geom_point(aes(colour = what, shape = what), size = 4) +
  geom_text(aes(label = formatC(auc, 3, format = "f")), vjust = -1.2, size = 3.5, colour = INK) +
  scale_colour_manual(values = c("Country alone" = ORANGE, "Age, education and left-right" = BLUE)) +
  scale_shape_manual(values = c("Country alone" = 16, "Age, education and left-right" = 15)) +
  scale_x_continuous(limits = c(0.64, 0.72)) +
  labs(title = "Country against three facts about you: it depends who counts",
       subtitle = "Area under the ROC curve, 10-fold cross-validation. The three facts may bend and interact.",
       x = NULL, y = NULL, caption = SOURCE) +
  theme_study() + no_horizontal
save_figure("supervised-p7-country-test", p7, height = 4)
