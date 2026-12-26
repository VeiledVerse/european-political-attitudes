# Study 1, continued: how well does a model work in a country it wasn't trained
# on, and how many interviews in that country are worth as much? Reads the survey
# in data/, writes figures/transfer-*.png and the "transfer" part of
# reports/results.json.

source("code/common.R")
suppressPackageStartupMessages(library(glmnet))

WORKERS <- 10
INTERVIEWS <- c(25, 50, 100, 150, 200, 250, 300)
DRAWS <- 30  # per country: more give steadier averages and take longer


# ── STEP 1: The people ────────────────────────────────────────────────────────
# The same people, answers and line between open and restrictive as study 1, all
# without weights.

personal <- setdiff(names(question_names), "cntry")
survey <- load_survey(c(personal, target_items))
survey$restrictive <- as.integer(rowMeans(survey[target_items]) > 2)
people <- na.omit(survey[c("cntry", "restrictive", personal)])
countries <- sort(unique(people$cntry))
stopifnot(nrow(people) == 37318, length(countries) == 30,
          min(table(people$cntry)) > max(INTERVIEWS) + 200)


# ── STEP 2: Send the model to each country ────────────────────────────────────
# Every score is the AUC inside one country: how often a random restrictive
# person there gets a higher score than a random open one.

auc <- function(y, score) {
  ranks <- rank(score)
  n1 <- sum(y)
  (sum(ranks[y == 1]) - n1 * (n1 + 1) / 2) / n1 / (length(y) - n1)
}

# Folds with the same mix of restrictive and open people.
mixed_folds <- function(y, k = 5) {
  folds <- integer(length(y))
  for (class in 0:1) {
    of_class <- which(y == class)
    folds[of_class] <- sample(rep_len(sample(k), length(of_class)))
  }
  folds
}

# Logistic regression with a ridge penalty. 25 people can't settle 20 answers, so
# the penalty pulls their weights towards 0, as hard as cross-validation says. With
# `start`, a score per person, the answers only correct that score, and 0 means no
# change.
ridge <- function(x, y, start = NULL, ...) {
  # glmnet warns about fewer than 8 people of one kind. That's part of the test.
  suppressWarnings(cv.glmnet(x, y, family = "binomial", alpha = 0, offset = start,
                             foldid = mixed_folds(y), nlambda = 30, ...))
}
score <- function(fit, x, start = NULL) {
  drop(predict(fit, x, s = "lambda.min", newoffset = start))
}

# Logistic regression on the 29 other countries. Each has its own level. Without
# that, an answer would mix what it says about people with how their countries differ,
# and travel worse.
train_elsewhere <- function(x, y, country) {
  levels <- model.matrix(~ 0 + country)
  fit <- coef(glm.fit(cbind(x, levels), y, family = binomial()))
  own_level <- fit[-seq_len(ncol(x))]
  list(weights = fit[seq_len(ncol(x))], level = mean(own_level),
       levels = drop(levels %*% own_level))
}

# One country's results: the model from the other 29 (imported), a model from
# some interviews there (local), and one that starts from the imported model and
# corrects it with those interviews (both).
travel <- function(code, people, draws) {
  set.seed(SEED + match(code, countries))
  here <- people$cntry == code
  y <- people$restrictive[here]
  elsewhere <- as.matrix(people[!here, personal])
  centre <- colMeans(elsewhere)
  spread <- apply(elsewhere, 2, sd)
  x <- scale(as.matrix(people[here, personal]), centre, spread)

  # The new country gets the average level.
  imported <- train_elsewhere(scale(elsewhere, centre, spread),
                              people$restrictive[!here], people$cntry[!here])
  from_elsewhere <- drop(x %*% imported$weights) + imported$level

  # For comparison, a model trained on all the country's own people, each scored by
  # a version that hasn't seen them.
  own <- ridge(x, y, keep = TRUE)
  own_score <- own$fit.preval[, own$index["min", ]]

  scores <- replicate(draws, {
    order <- sample(length(y))
    # The people after the last interview are never trained on, so every number of
    # interviews is scored on the same ones.
    test <- order[-seq_len(max(INTERVIEWS))]
    by_n <- sapply(INTERVIEWS, function(n) {
      asked <- order[seq_len(n)]
      # Too few of one kind to learn from: a coin flip, or the imported model.
      if (min(sum(y[asked]), sum(1 - y[asked])) < 3) {
        return(c(local = 0.5, both = auc(y[test], from_elsewhere[test])))
      }
      local <- ridge(x[asked, ], y[asked])
      both <- ridge(x[asked, ], y[asked], from_elsewhere[asked])
      c(local = auc(y[test], score(local, x[test, ])),
        both = auc(y[test], score(both, x[test, ], from_elsewhere[test])))
    })
    colnames(by_n) <- INTERVIEWS
    rbind(by_n, imported = auc(y[test], from_elsewhere[test]))
  })

  # The imported model with one answer weighed the way this country weighs it, and
  # the other 19 left alone. The new weight always comes from other people than the
  # ones it scores.
  folds <- mixed_folds(y)
  corrected <- sapply(personal, function(question) {
    clue <- x[, question]
    score <- from_elsewhere
    for (fold in unique(folds)) {
      learn <- folds != fold
      fit <- glm.fit(cbind(1, clue[learn]), y[learn], offset = from_elsewhere[learn],
                     family = binomial())
      score[!learn] <- score[!learn] + clue[!learn] * coef(fit)[2]
    }
    auc(y, score)
  })

  left_right <- as.numeric(pROC::ci.auc(y, people[here, "lrscale"], direction = "<",
                                        quiet = TRUE))
  fit <- summary(glm(y ~ x, family = binomial))$coefficients[-1, ]
  list(
    people = length(y),
    imported = auc(y, from_elsewhere), own = auc(y, own_score),
    rate = mean(y), predicted_rate = mean(plogis(from_elsewhere)),
    rate_elsewhere = mean(tapply(people$restrictive[!here], people$cntry[!here], mean)),
    scores = scores,
    left_right = data.frame(auc = left_right[2], low = left_right[1],
                            high = left_right[3]),
    corrected = corrected,
    effects = setNames(fit[, 1], personal), errors = setNames(fit[, 2], personal)
  )
}

# A placebo: the same people, dealt at random into 30 made-up countries of the same
# sizes. If the real result is about countries, it should be gone here.
set.seed(SEED)
dealt <- transform(people, cntry = sample(cntry))

# The new R processes start empty, so each job loads glmnet. force() fixes the
# arguments now, not when the job runs.
job <- function(code, people, draws) {
  force(code); force(people); force(draws)
  function() { library(glmnet); travel(code, people, draws) }
}

# Does boosting, the best model of study 1, travel better? It starts from the same
# country levels, so it isn't at a disadvantage.
boosted <- function(code) {
  force(code)
  function() {
    set.seed(SEED)
    here <- people$cntry == code
    others <- people[!here, ]
    others$level <- train_elsewhere(scale(as.matrix(others[personal])),
                                    others$restrictive, others$cntry)$levels
    fit <- gbm::gbm(reformulate(c(personal, "offset(level)"), "restrictive"), data = others,
                    distribution = "bernoulli", n.trees = 200, interaction.depth = 4,
                    shrinkage = 0.05, n.minobsinnode = 20)
    # The levels are left out here, and gbm warns about that. The score only has to
    # rank people of one country, who all share one level.
    scores <- suppressWarnings(predict(fit, people[here, personal], n.trees = 200))
    auc(people$restrictive[here], scores)
  }
}
jobs <- c(setNames(lapply(countries, job, people, DRAWS), countries),
          setNames(lapply(countries, boosted), paste("boosted", countries)),
          setNames(lapply(countries, job, dealt, DRAWS / 10), paste("placebo", countries)))
done <- run_side_by_side(jobs, WORKERS, needs = c(
  "SEED", "INTERVIEWS", "people", "personal", "countries", "auc", "mixed_folds",
  "ridge", "score", "train_elsewhere", "travel"))
placebo <- done[paste("placebo", countries)]
boosted_auc <- unlist(done[paste("boosted", countries)])
done <- done[countries]

pick <- function(what) sapply(done, `[[`, what, simplify = what != "scores")
average <- function(scores) apply(scores, 1:2, mean)
curves <- sapply(pick("scores"), average, simplify = "array")  # model, interviews, country
curve <- apply(curves, 1:2, mean)


# ── STEP 3: How many interviews are worth as much? ────────────────────────────
# The first number of local interviews where the local model catches up with the
# imported one, on average over the countries, on a straight line between the
# numbers tried. Infinite if it never does.

leads <- curves["local", , ] - curves["imported", , ]
break_even <- function(which_countries) {
  crossing(rowMeans(leads[, which_countries, drop = FALSE]))
}
crossing <- function(lead) {
  after <- which(lead >= 0)[1]
  if (is.na(after)) return(Inf)
  if (after == 1) return(INTERVIEWS[1])
  before <- after - 1
  INTERVIEWS[before] - lead[before] * (INTERVIEWS[after] - INTERVIEWS[before]) /
    (lead[after] - lead[before])
}
each_country <- sapply(seq_along(countries), break_even)

# Another set of 30 countries would give another number: draw them again.
set.seed(SEED)
redrawn <- replicate(2000, break_even(sample(length(countries), replace = TRUE)))

# How much do the numbers of countries depend on which interviews were drawn? Draw
# the draws again.
quick_and_never <- replicate(1000, {
  each <- sapply(pick("scores"), function(scores) {
    lead <- scores["local", , ] - scores["imported", , ]
    crossing(rowMeans(lead[, sample(DRAWS, replace = TRUE)]))
  })
  c(sum(each <= 100), sum(is.infinite(each)))
})
other_draws <- apply(quick_and_never, 1, quantile, c(0.025, 0.975), type = 1)

# Do the answers weigh the same everywhere? Cochran's Q compares how far a
# question's effect differs between countries with how far it would by luck.
same_everywhere <- function(question) {
  b <- pick("effects")[question, ]
  w <- 1 / pick("errors")[question, ]^2
  q <- sum(w * (b - weighted.mean(b, w))^2)
  pchisq(q, length(b) - 1, lower.tail = FALSE)
}

# How many Slovak interviews does it take to see which way left-right position
# points there? This counts the draws where the left is more restrictive.
right_step <- function(data) {
  coef(glm(restrictive ~ lrscale, binomial, data))[["lrscale"]]
}
slovaks <- people[people$cntry == "SK", ]
set.seed(SEED)
slovak_draws <- sapply(INTERVIEWS, function(n) {
  mean(replicate(1000, suppressWarnings(right_step(slovaks[sample(nrow(slovaks), n), ])) < 0))
})
slovak_answers <- survey[survey$cntry == "SK" & !is.na(survey$restrictive), ]
slovak_share <- function(positions) {
  who <- slovak_answers$lrscale %in% positions
  weighted.mean(slovak_answers$restrictive[who], slovak_answers$pspwght[who])
}


# ── STEP 4: Figures ───────────────────────────────────────────────────────────

lines <- c(both = "Both together", local = "Only local interviews",
           imported = "Only the 29 other countries")
shown <- data.frame(interviews = rep(INTERVIEWS, each = 3), model = rownames(curve),
                    auc = as.vector(curve))
line_colours <- c(both = INK, local = BLUE, imported = ORANGE)
at_end <- shown[shown$interviews == max(INTERVIEWS), ]
elsewhere_people <- nrow(people) - mean(pick("people"))
save_figure("transfer-p1-local-interviews", width = 9, height = 4.8, plot =
  ggplot(shown, aes(interviews, auc, colour = model)) +
  geom_vline(xintercept = break_even(countries), colour = GREY, linetype = "dashed") +
  geom_line(linewidth = 1) +
  geom_point(size = 2) +
  geom_text(data = at_end, aes(label = lines[model]), hjust = 0, nudge_x = 6, size = 3.7) +
  annotate("text", x = break_even(countries) + 4, y = 0.625, hjust = 0, size = 3.7,
           colour = MUTED, label = paste("they meet at", round(break_even(countries)))) +
  scale_colour_manual(values = line_colours, guide = "none") +
  scale_x_continuous(breaks = INTERVIEWS, limits = c(25, 400)) +
  labs(title = paste("Averaged over 30 countries, the scores meet at about",
                     round(break_even(countries), -2), "local interviews"),
       subtitle = "How well a model ranks people inside a country (AUC)",
       x = "Interviews in the country itself", y = NULL, caption = SOURCE) +
  theme_study() + theme(panel.grid.major.x = element_blank()))

left_right <- do.call(rbind, lapply(countries, function(code) {
  data.frame(country = country_names[[code]], done[[code]]$left_right)
}))
left_right$beaten <- ifelse(
  each_country <= 100, "100 local interviews or fewer match the other 29 countries",
  "It takes more than 100")
save_figure("transfer-p2-left-right", height = 6.4, plot =
  ggplot(left_right, aes(auc, reorder(country, auc))) +
  geom_vline(xintercept = 0.5, colour = GREY) +
  geom_linerange(aes(xmin = low, xmax = high), colour = GREY, linewidth = 0.8) +
  geom_point(aes(colour = beaten, shape = beaten), size = 2.6) +
  scale_colour_manual(values = c(ORANGE, BLUE)) +
  scale_shape_manual(values = c(17, 16)) +
  labs(title = "The right is more restrictive in Austria, the left in Slovakia",
       subtitle = paste("How well being further right ranks people as restrictive (AUC),",
                        "with 95% intervals.\n0.5: it says nothing."),
       x = NULL, y = NULL, caption = SOURCE) +
  theme_study() + theme(panel.grid.major.y = element_blank()))


# ── STEP 5: Save what the report quotes ───────────────────────────────────────
# JSON has no infinity: 9999 interviews means "not within the numbers tried".

save_results("transfer", list(
  people = nrow(people), elsewhere = elsewhere_people, draws = DRAWS,
  imported = mean(pick("imported")), own = mean(pick("own")),
  boosted = mean(boosted_auc),
  placebo = list(imported = mean(sapply(placebo, `[[`, "imported")),
                 local_at_300 = mean(sapply(placebo, function(d) {
                   average(d$scores)["local", "300"]
                 }))),
  curve = data.frame(interviews = INTERVIEWS, t(curve)),
  break_even = break_even(countries),
  break_even_interval = pmin(9999, quantile(redrawn, c(0.025, 0.975), type = 1,
                                            names = FALSE)),
  caught_up = list(by_100 = sum(each_country <= 100), by_200 = sum(each_country <= 200),
                   not_by_300 = sum(is.infinite(each_country)),
                   by_100_range = other_draws[, 1], not_by_300_range = other_draws[, 2]),
  rate_error = mean(abs(pick("predicted_rate") - pick("rate"))),
  rate_error_of_average = mean(abs(pick("rate_elsewhere") - pick("rate"))),
  slovakia = list(
    left = slovak_share(0:3), right = slovak_share(8:10),
    draws = 1000, seen = data.frame(interviews = INTERVIEWS, share = slovak_draws)),
  same_everywhere = lapply(setNames(nm = personal), same_everywhere),
  by_country = data.frame(
    code = countries, country = unname(country_names[countries]),
    people = pick("people"), break_even = pmin(each_country, 9999),
    imported = pick("imported"), own = pick("own"),
    rate = pick("rate"), predicted_rate = pick("predicted_rate"),
    left_right = left_right$auc, left_right_low = left_right$low,
    left_right_high = left_right$high),
  # The AUC of the imported model after correcting the weight of one answer.
  corrected = data.frame(code = countries, t(pick("corrected")))
))
