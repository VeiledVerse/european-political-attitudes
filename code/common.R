# Shared by both studies: loads the survey, averages it with weights, saves the
# numbers the reports quote and sets the look of the figures.

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
})

if (basename(getwd()) == "code") setwd("..")
dir.create("figures", showWarnings = FALSE)
SEED <- 77


# ── The survey ────────────────────────────────────────────────────────────────

# Lowest and highest valid answer per question, with the meaning of both ends
# from the survey's codebook. Codes outside the range, like 77 (refused) and 88
# (don't know), become NA.
valid_range <- list(
  # How many immigrants to allow: 1 many, 4 none.
  imsmetn  = c(1, 4),    # same ethnic group as most people
  imdfetn  = c(1, 4),    # another ethnic group
  impcntr  = c(1, 4),    # from poorer countries outside Europe
  # What immigrants do to the country.
  imbgeco  = c(0, 10),   # economy: 0 bad, 10 good
  imueclt  = c(0, 10),   # culture: 0 undermine, 10 enrich
  imwbcnt  = c(0, 10),   # place to live: 0 worse, 10 better
  # The person.
  gndr     = c(1, 2),    # 1 man, 2 woman
  agea     = c(15, 110), # years
  eisced   = c(1, 7),    # education: 1 less than lower secondary, 7 master's or more
  brncntr  = c(1, 2),    # born in the country: 1 yes, 2 no
  domicil  = c(1, 5),    # 1 big city, 5 countryside
  hincfel  = c(1, 4),    # on their income: 1 living comfortably, 4 very difficult
  pdwrk    = c(0, 1),    # 1 in paid work
  uempla   = c(0, 1),    # 1 unemployed and looking for a job
  netusoft = c(1, 5),    # internet: 1 never, 5 every day
  rlgblg   = c(1, 2),    # belongs to a religion: 1 yes, 2 no
  rlgatnd  = c(1, 7),    # religious services: 1 every day, 7 never
  # Politics.
  lrscale  = c(0, 10),   # 0 left, 10 right
  euftf    = c(0, 10),   # EU unification: 0 gone too far, 10 should go further
  polintr  = c(1, 4),    # interest in politics: 1 very, 4 not at all
  gincdif  = c(1, 5),    # the state should cut income gaps: 1 agree, 5 disagree
  # Trust in institutions: 0 none, 10 complete.
  trstprl  = c(0, 10),   # parliament
  trstlgl  = c(0, 10),   # legal system
  trstplc  = c(0, 10),   # police
  trstplt  = c(0, 10),   # politicians
  trstprt  = c(0, 10),   # parties
  # Satisfaction: 0 extremely dissatisfied, 10 extremely satisfied.
  stfgov   = c(0, 10),   # government
  stfdem   = c(0, 10),   # democracy
  stfeco   = c(0, 10),   # economy
  stfhlth  = c(0, 10),   # health services: 0 extremely bad, 10 extremely good
  # Daily life and other people.
  happy    = c(0, 10),   # 0 extremely unhappy, 10 extremely happy
  ppltrst  = c(0, 10),   # 0 can't be too careful, 10 most can be trusted
  pplfair  = c(0, 10),   # 0 most take advantage, 10 most try to be fair
  sclmeet  = c(1, 7)     # meets people: 1 never, 7 every day
)

# Country and 20 answers about the person, which study 1 predicts from, with the
# names the figures use.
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

# What study 1 predicts: how many immigrants to allow. High is restrictive.
target_items <- c("imsmetn", "imdfetn", "impcntr")

design_columns <- c(
  "cntry",
  "pspwght",   # makes a sample look like its country: for one country's rate
  "anweight",  # also counts countries by population: for Europeans as a whole
  "psu",       # the cluster a person was drawn in: neighbours are alike
  "stratum",   # the part of the country that cluster was drawn from
  "inwds",     # start of the interview
  "mode"       # 1 in person, 2 by video
)

# The design columns plus `variables`, one row per person.
load_survey <- function(variables) {
  file <- "data/ESS11e04_1.csv"
  header <- strsplit(readLines(file, n = 1), ",")[[1]]
  header <- gsub('"', "", header)
  keep <- c(design_columns, variables)
  # "NULL" skips a column. The file has 691, and reading them all is slow.
  survey <- read.csv(file, colClasses = ifelse(header %in% keep, NA, "NULL"))
  for (v in variables) {
    x <- survey[[v]]
    survey[[v]][x < valid_range[[v]][1] | x > valid_range[[v]][2]] <- NA
  }
  attr(survey, "columns_in_file") <- length(header)
  survey
}

country_names <- c(
  AT = "Austria", BE = "Belgium", BG = "Bulgaria", CH = "Switzerland",
  CY = "Cyprus", DE = "Germany", EE = "Estonia", ES = "Spain", FI = "Finland",
  FR = "France", GB = "United Kingdom", GR = "Greece", HR = "Croatia",
  HU = "Hungary", IE = "Ireland", IL = "Israel", IS = "Iceland", IT = "Italy",
  LT = "Lithuania", LV = "Latvia", ME = "Montenegro", NL = "Netherlands",
  NO = "Norway", PL = "Poland", PT = "Portugal", RS = "Serbia", SE = "Sweden",
  SI = "Slovenia", SK = "Slovakia", UA = "Ukraine"
)


# ── Weighted averages ─────────────────────────────────────────────────────────

# One row per group, one column per variable. People who skipped a question are
# left out of that question's average, and stay in the others.
weighted_means <- function(x, group, w = rep(1, length(group))) {
  x <- as.matrix(x)
  answered <- !is.na(x)
  x[!answered] <- 0
  rowsum(x * w, group) / rowsum(answered * w, group)
}


# ── Results ───────────────────────────────────────────────────────────────────

# The reports read their numbers from this file, so text and results can't drift
# apart. Each study replaces its own section and leaves the other alone.
save_results <- function(section, results, file = "reports/results.json") {
  all <- if (file.exists(file)) jsonlite::read_json(file) else list()
  all[[section]] <- results
  all <- all[order(names(all), decreasing = TRUE)]
  jsonlite::write_json(all, file, auto_unbox = TRUE, digits = 6, pretty = TRUE,
                       dataframe = "rows", rownames = FALSE)
}


# ── Slow jobs, side by side ───────────────────────────────────────────────────

# Runs a named list of functions on several R processes and returns their
# results under the same names. `needs` names the objects the jobs use. Put the
# slowest job first, or everything ends up waiting for it.
run_job <- function(job) job()
run_side_by_side <- function(jobs, workers, needs = character()) {
  # Hand the workers this project's packages without starting renv in each one:
  # it takes a lock as it starts, so they'd wait for one another.
  Sys.setenv(R_LIBS = paste(.libPaths(), collapse = .Platform$path.sep),
             RENV_CONFIG_AUTOLOADER_ENABLED = "FALSE")
  on.exit(Sys.unsetenv(c("R_LIBS", "RENV_CONFIG_AUTOLOADER_ENABLED")))
  cluster <- parallel::makePSOCKcluster(min(workers, length(jobs)))
  on.exit(parallel::stopCluster(cluster), add = TRUE)
  parallel::clusterExport(cluster, needs)
  results <- parallel::clusterApplyLB(cluster, jobs, run_job)
  setNames(results, names(jobs))
}


# ── Figures ───────────────────────────────────────────────────────────────────

BLUE   <- "#257de0"
ORANGE <- "#f47230"
GREY   <- "#b8b8b8"
INK    <- "#191919"
MUTED  <- "#666666"
FAINT  <- "#e6e6e6"
SOURCE <- "European Social Survey, Round 11 (2023-24)"

theme_study <- function(base_size = 12) {
  theme_minimal(base_size = base_size) +
    theme(
      text = element_text(colour = INK),
      plot.title = element_text(face = "bold", size = rel(1.2)),
      plot.subtitle = element_text(colour = MUTED, margin = margin(b = 10)),
      plot.caption = element_text(colour = MUTED, size = rel(0.75), hjust = 0,
                                  margin = margin(t = 10)),
      plot.title.position = "plot",
      plot.caption.position = "plot",
      plot.margin = margin(12, 16, 10, 12),
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(colour = FAINT, linewidth = 0.4),
      axis.text = element_text(colour = MUTED),
      axis.title = element_text(colour = MUTED, size = rel(0.9)),
      strip.text = element_text(colour = INK, face = "bold", hjust = 0),
      legend.position = "top",
      legend.justification = "left",
      legend.title = element_blank()
    )
}

save_figure <- function(name, plot, width = 8, height = 5) {
  ggsave(file.path("figures", paste0(name, ".png")), plot, width = width,
         height = height, dpi = 200, bg = "white")
}

percent <- function(x, digits = 0) paste0(formatC(100 * x, digits, format = "f"), "%")
