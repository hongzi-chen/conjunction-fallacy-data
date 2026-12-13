# ===========================================================================
#  Analysis code for
#    "The conjunction fallacy: relevance or informativity?"
#
#  Version of 2026-12-10 (English identifiers, comments removed).
#
#  Data (folder data/): one CSV per experiment, one row per participant.
#    Ex1.csv -> Experiment 1  (3 x 2 cultural prime x conversational relevance)
#    Ex2.csv -> Experiment 2  (2 x 2 context x question space)
#    Ex3.csv -> Experiment 3  (mathematical informativity: low/medium/high)
#    Ex4.csv -> Experiment 4  (dice paradigm, clear vs unclear probability space)
#    Ex5.csv -> Experiment 5  (2 x 2 mathematical informativity x representativeness)
#
#  File numbers now follow the order of the experiments in the manuscript.
#
#  How to run
#    RStudio : open this file and click Source.
#    Terminal: Rscript code/analysis.R     (from the repository root)
#  Requires R >= 4.0 and the packages dplyr, tidyr, readr, openxlsx
#  (MASS is used through MASS::polr and ships with R).
#  Results are written to Paper_Results/Experiment{1..5}_Results.xlsx.
#  Every workbook contains a Table_index sheet that says which manuscript
#  table each output sheet corresponds to.
# ===========================================================================


library(dplyr)
library(tidyr)
library(readr)
library(openxlsx)

validate_input <- function(d, id) {
  groups <- paste0("g", seq_len(c(6, 4, 3, 2, 4)[id]))
  ranks <- paste0("Q2_Response_R", LETTERS[1:3])
  limits <- list(c(4,4,2,NA,2), c(7,3,3,3), c(7,2), c(2,2), c(3,7,7))[[id]]
  items <- if (id == 2) c("Q1_Response", ranks) else paste0("Q", seq_along(limits), "_Response")
  required <- c("Group", "Questionnaire number", "Age", "Major", items)
  fail <- function(...) stop("Ex", id, ": ", ..., call. = FALSE)
  missing <- setdiff(required, names(d))
  if (length(missing)) fail("Missing columns: ", paste(missing, collapse = ", "))
  check <- function(ok, label) {
    bad <- which(is.na(ok) | !ok)
    if (length(bad)) fail(label, " at data row(s) ", paste(head(bad, 10), collapse = ", "))
  }
  check(d$Group %in% groups, "Invalid group")
  if (!all(groups %in% d$Group)) fail("Missing experimental group")
  key <- d[c("Group", "Questionnaire number")]
  check(is.na(d[["Questionnaire number"]]) | !duplicated(key), "Duplicate group and questionnaire ID")
  for (i in which(!is.na(limits))) {
    v <- d[[items[i]]]
    if (!is.numeric(v)) fail(items[i], " must contain numeric codes")
    active <- rep(TRUE, nrow(d))
    if (id == 1 && i == 3) active <- d$Group %in% groups[1:4]
    if (id == 4) active <- d$Group == groups[i]
    check(!active | v %in% seq_len(limits[i]), paste("Invalid or missing", items[i]))
  }
  if (id == 1) {
    v <- d$Q4_Response
    check(!is.na(v) & grepl("^[A-D]{1,4}$", v) &
          !vapply(strsplit(as.character(v), ""), anyDuplicated, integer(1)),
          "Q4 must contain unique letters A-D")
  }
  if (id == 2) {
    check(apply(d[ranks], 1, function(x) setequal(x, 1:3)), "Ranks must permute 1,2,3")
  }
  invisible(TRUE)
}

read_experiment <- function(id) {
  d <- read_csv(experiment_file(id), locale = locale(encoding = "UTF-8"),
                show_col_types = FALSE, name_repair = "unique_quiet")
  if (nrow(problems(d))) stop("CSV parsing errors in Ex", id)
  validate_input(d, id)
  d
}

clean_experiment <- function(d) {
  keep <- complete.cases(d[c("Group", "Questionnaire number", "Age", "Major")])
  if (!setequal(unique(d$Group), unique(d$Group[keep]))) stop("Empty group after exclusions")
  d[keep, ] %>% dplyr::select(-starts_with("..."))
}

flow_table <- function(raw, clean) {
  raw %>% group_by(Group) %>%
    summarise(Raw = n(), Missing_ID = sum(is.na(`Questionnaire number`)),
              Missing_age = sum(is.na(Age)), Missing_major = sum(is.na(Major)), .groups = "drop") %>%
    left_join(count(clean, Group, name = "Included"), by = "Group") %>%
    mutate(Excluded = Raw - Included)
}

model_terms <- function(fit) {
  b <- coef(fit)
  se <- sqrt(diag(vcov(fit)))[names(b)]
  data.frame(Term = names(b), Estimate = b, SE = se, z = b/se,
             p_value = 2 * pnorm(-abs(b/se)), OR = exp(b),
             CI_lower = exp(b - 1.96*se), CI_upper = exp(b + 1.96*se),
             row.names = NULL)
}

thresholds <- function(fit) {
  z <- fit$zeta
  counts <- table(model.response(model.frame(fit)))
  valid <- head(counts, -1) > 0 & tail(counts, -1) > 0
  data.frame(Cutpoint = names(z), Estimate = ifelse(valid, z, NA_real_),
             SE = ifelse(valid, sqrt(diag(vcov(fit)))[names(z)], NA_real_),
             Status = ifelse(valid, "Estimated", "Empty adjacent level; boundary not estimable"),
             row.names = NULL)
}

show_ordinal <- function(fit) {
  cat("\nPredictor odds ratios and Wald intervals\n")
  print(model_terms(fit), row.names = FALSE)
  cat("\nOrdered cutpoints (logit scale)\n")
  print(thresholds(fit), row.names = FALSE)
}

formula_text <- function(fit) paste(deparse(formula(fit)), collapse = " ")

compare_models <- function(reduced, full, effect) {
  a <- model.frame(reduced)
  b <- model.frame(full)
  stopifnot(identical(rownames(a), rownames(b)), identical(model.response(a), model.response(b)))
  small <- logLik(reduced)
  large <- logLik(full)
  df <- attr(large, "df") - attr(small, "df")
  stat <- 2 * as.numeric(large - small)
  stopifnot(df > 0, stat > -1e-6)
  data.frame(Effect = effect, Reduced = formula_text(reduced), Fitted = formula_text(full),
             df = df, Chi_sq = max(0, stat), p_value = pchisq(max(0, stat), df, lower.tail = FALSE))
}

factor_tests <- function(null, main, full, without_first, without_second, labels) {
  bind_rows(compare_models(null, full, "Full vs null"),
            compare_models(without_first, main, labels[1]),
            compare_models(without_second, main, labels[2]),
            compare_models(main, full, "Interaction"))
}

model_report <- function(tables, outcome, coding, reference, fit, tests, additive = NULL) {
  info <- data.frame(Tables = tables, Outcome = outcome, Coding = coding,
                     Reference = reference, N = nrow(model.frame(fit)))
  terms <- function(m, type) {
    data.frame(info, Model = type, Formula = formula_text(m), model_terms(m))
  }
  result <- list(Tests = data.frame(info, tests), Coefficients = terms(fit, "Full"))
  if (!is.null(additive)) {
    result$Coefficients <- bind_rows(result$Coefficients, terms(additive, "Additive"))
  }
  if (inherits(fit, "polr")) {
    result$Cutpoints <- data.frame(info, thresholds(fit))
  }
  result
}

save_results <- function(id, original, reports, extra = list()) {
  combined <- bind_rows(lapply(reports, function(x) x$Tests))
  print(combined[, c("Outcome", "Effect", "df", "Chi_sq", "p_value")], row.names = FALSE)
  detail <- list(Model_tests = combined,
                 Model_coefficients = bind_rows(lapply(reports, function(x) x$Coefficients)))
  cuts <- bind_rows(lapply(reports, function(x) x$Cutpoints))
  if (nrow(cuts)) detail$Cutpoints <- cuts
  map <- list(
    c("Q4_Selection_Rate", "Descriptive_stats", "Model_coefficients", "Model_tests"),
    c("DV1_Descriptive", "Model_tests", "DV2_Descriptive", "Model_coefficients", "Model_tests"),
    c("DV1_Descriptive", "Model_tests", "DV2_Descriptive", "Model_tests"),
    c("Descriptive_stats", "Model_coefficients", "Model_tests"),
    c("DV1_Descriptive", "Model_coefficients", "Model_tests", "DV2_Descriptive",
      "Model_tests", "DV3_Descriptive", "Model_tests"))
  index <- bind_rows(lapply(reports, function(r) {
    row <- r$Tests[1, c("Tables", "Outcome", "Coding", "Reference", "N")]
    ends <- as.integer(strsplit(row$Tables, "-", fixed = TRUE)[[1]])
    data.frame(Table = seq(ends[1], ends[2]), row[, -1], row.names = NULL)
  }))
  if (id == 1) index <- bind_rows(data.frame(Table = 1, Outcome = "Q1.4",
    Coding = "Multiple selection; percentage within group", Reference = "Group N",
    N = sum(extra$Sample_flow$Included)), index)
  index$Sheet <- map[[id]]
  sheets <- c(original, list(Table_index = index), detail, extra)
  file <- file.path(results_dir, sprintf("Experiment%d_Results.xlsx", id))
  book <- createWorkbook()
  header <- createStyle(fgFill = "#155865", fontColour = "#FFFFFF", textDecoration = "bold")
  for (sheet in names(sheets)) {
    tab <- sheets[[sheet]]
    addWorksheet(book, sheet)
    writeData(book, sheet, tab, headerStyle = header)
    freezePane(book, sheet, firstRow = TRUE)
    widths <- vapply(tab, function(x) max(nchar(as.character(x)), na.rm = TRUE), numeric(1))
    setColWidths(book, sheet, seq_along(tab), widths = pmin(70, pmax(13, widths+3, nchar(names(tab))+3)))
  }
  saveWorkbook(book, file, overwrite = TRUE)
  message("Saved ", file)
}

summary_p <- function(x) {
  ifelse(x > 0 & x < 0.00005, x, round(x, 4))
}

safe_lr <- function(aov_obj, col_name) {
  vals <- aov_obj[[col_name]]
  if (length(vals) != 2 || !is.finite(vals[2])) stop("Invalid comparison: ", col_name)
  as.numeric(vals[2])
}

# ---------------------------------------------------------------------------
# Locate the script, the data folder and the results folder.
# The script can be run from anywhere: when it is sourced from RStudio or
# called as Rscript code/analysis.R it finds data/ next to code/ by itself.
# ---------------------------------------------------------------------------
local({
  args <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", args, value = TRUE)
  if (length(f)) {
    assign("script_dir", dirname(normalizePath(sub("^--file=", "", f[1]))), envir = .GlobalEnv)
  } else if (!is.null(sys.frames()[[1]]$ofile)) {
    assign("script_dir", dirname(normalizePath(sys.frames()[[1]]$ofile)), envir = .GlobalEnv)
  } else if (requireNamespace("rstudioapi", quietly = TRUE) && rstudioapi::isAvailable()) {
    assign("script_dir", dirname(normalizePath(rstudioapi::getSourceEditorContext()$path)), envir = .GlobalEnv)
  } else {
    assign("script_dir", normalizePath(getwd()), envir = .GlobalEnv)
  }
})

has_data <- function(p) all(file.exists(file.path(p, sprintf("Ex%d.csv", 1:5))))

# Repository root: the folder that holds data/ and code/ (or, if the five CSVs
# sit next to the script, the folder that holds the script).
repo_root <- if (has_data(file.path(script_dir, "data"))) {
  script_dir
} else if (has_data(script_dir)) {
  script_dir
} else if (has_data(file.path(script_dir, "..", "data"))) {
  normalizePath(file.path(script_dir, ".."))
} else {
  script_dir
}

data_dir <- getOption("linda.data_dir",
                      if (has_data(file.path(repo_root, "data")))
                        file.path(repo_root, "data") else repo_root)

results_dir <- file.path(repo_root, "Paper_Results")
if (!dir.exists(results_dir)) dir.create(results_dir, recursive = TRUE)

experiment_file <- function(number) {
  filename <- sprintf("Ex%d.csv", number)
  path <- file.path(data_dir, filename)
  if (!file.exists(path)) {
    if (!interactive()) stop("File not found: ", path)
    message(sprintf("Select %s for Experiment %d (UTF-8 CSV).", filename, number))
    path <- file.choose()
    if (basename(path) != filename) stop("Expected ", filename)
  }
  message(sprintf("Experiment %d: reading %s", number, path))
  path
}

# Experiment 1

data_raw <- read_experiment(1)
data_clean <- clean_experiment(data_raw)

cat("\n========== Experiment 1 Cleaning Results ==========\n")
cat("Raw rows:", nrow(data_raw), "-> Cleaned rows:", nrow(data_clean), "\n")
cat("Excluded rows:", nrow(data_raw) - nrow(data_clean), "\n\n")

cat("Sample sizes per group after cleaning:\n")
print(table(data_clean$Group, dnn = "Group"))

data_clean <- data_clean %>%
  mutate(
    Prime = case_when(
      Group %in% c("g1", "g2") ~ "Collectivism",
      Group %in% c("g3", "g4") ~ "Individualism",
      Group %in% c("g5", "g6") ~ "Control"
    ) %>% factor(levels = c("Control", "Collectivism", "Individualism")),
    Relevance = case_when(
      Group %in% c("g1", "g3", "g5") ~ "HighRelevance",
      Group %in% c("g2", "g4", "g6") ~ "LowRelevance"
    ) %>% factor(levels = c("LowRelevance", "HighRelevance"))
  )

cat("Sample sizes per group (Prime x Relevance):\n")
print(table(data_clean$Prime, data_clean$Relevance, dnn = c("Prime", "Relevance")))

cat("\n", strrep("=", 50), "\n",
    "  Experiment 1 - Core DV: Conjunction Fallacy (Binary Logistic Regression)\n",
    strrep("=", 50), "\n\n", sep = "")

data_clean <- data_clean %>%
  mutate(CF_error = if_else(Q5_Response == 2, 1L, 0L))

cat("========== Descriptive Statistics: CF Rate (Prime x Relevance) ==========\n")
dv_desc <- data_clean %>%
  group_by(Prime, Relevance) %>%
  summarise(
    n            = n(),
    CF_freq      = sum(CF_error),
    CF_rate      = round(mean(CF_error), 4),
    SE           = round(sqrt(CF_rate * (1 - CF_rate) / n), 4),
    .groups      = "drop"
  )
print(dv_desc)

data_clean <- data_clean %>%
  mutate(
    prime_col = if_else(Prime == "Collectivism", 1L, 0L),
    prime_ind = if_else(Prime == "Individualism", 1L, 0L)
  )

cat("\n========== Full Model: CF_error ~ prime_col * Relevance + prime_ind * Relevance ==========\n")
logit_full <- glm(CF_error ~ prime_col * Relevance + prime_ind * Relevance,
                  family = binomial, data = data_clean)
cat("--- Model Summary ---\n")
print(summary(logit_full))

cat("\n========== OR and 95% CI for Each Coefficient ==========\n")
print(model_terms(logit_full), row.names = FALSE)

null_model <- glm(CF_error ~ 1, family = binomial, data = data_clean)
lr_full <- anova(null_model, logit_full, test = "Chisq")
cat("\n========== Likelihood Ratio Test (Full Model vs Null Model) ==========\n")
print(lr_full)
mcfadden_R2_full <- 1 - (logit_full$deviance / null_model$deviance)
cat(sprintf("McFadden's pseudo-R² = %.4f\n", mcfadden_R2_full))

logit_main <- glm(CF_error ~ prime_col + prime_ind + Relevance,
                  family = binomial, data = data_clean)

logit_norel <- glm(CF_error ~ prime_col + prime_ind,
                   family = binomial, data = data_clean)
lr_relevance <- anova(logit_norel, logit_main, test = "Chisq")

logit_noprime <- glm(CF_error ~ Relevance,
                     family = binomial, data = data_clean)
lr_prime_all <- anova(logit_noprime, logit_main, test = "Chisq")

lr_interact <- anova(logit_main, logit_full, test = "Chisq")

cat("\n========== Likelihood Ratio Tests for Each Effect ==========\n")
cat("--- Prime Main Effect (Overall, 2 df) ---\n")
print(lr_prime_all)
cat("--- Relevance Main Effect ---\n")
print(lr_relevance)
cat("--- Prime x Relevance Interaction ---\n")
print(lr_interact)

p_prime     <- safe_lr(lr_prime_all, "Pr(>Chi)")
p_relevance <- safe_lr(lr_relevance, "Pr(>Chi)")
p_interact  <- safe_lr(lr_interact,  "Pr(>Chi)")

cat("\n========== Reduced Model (collectivism + control only, 4 groups): CF_error ~ prime_col * Relevance ==========\n")
data_4g <- data_clean %>% filter(Prime != "Individualism")
logit_4g <- glm(CF_error ~ prime_col * Relevance, family = binomial, data = data_4g)
cat("--- Model Summary ---\n")
print(summary(logit_4g))

cat("\n========== Reduced Model OR and 95% CI ==========\n")
print(model_terms(logit_4g), row.names = FALSE)

cat("\n", strrep("=", 50), "\n",
    "  Experiment 1 - DV2: Q4 Value Multiple-Selection\n",
    strrep("=", 50), "\n\n", sep = "")

data_q4 <- data_clean %>%
  mutate(Q4_list = strsplit(as.character(Q4_Response), "")) %>%
  tidyr::unnest(Q4_list) %>%
  rename(Letter = Q4_list)

cat("========== Q4 Selection Frequency by Letter (by Prime x Relevance) ==========\n")

q4_count <- data_q4 %>%
  distinct(Group, `Questionnaire number`, Letter, Prime, Relevance) %>%
  count(Prime, Relevance, Letter, name = "freq")
cat("Total N per group:\n")
group_n <- data_clean %>%
  count(Prime, Relevance, name = "N")
q4_rate <- q4_count %>%
  left_join(group_n, by = c("Prime", "Relevance")) %>%
  mutate(selection_rate = round(freq / N * 100, 2))
print(q4_rate %>% dplyr::select(Prime, Relevance, Letter, freq, selection_rate))

cat("\nExperiment 1: Q3 cultural prime recognition (g1-g4)\n")
recognition <- data_clean %>%
  filter(Group %in% paste0("g", 1:4)) %>%
  group_by(Group, Prime, Relevance) %>%
  summarise(N = n(), Correct_B = sum(Q3_Response == 2), Rate = Correct_B/N, .groups = "drop")
print(recognition)

cat("\n", strrep("=", 60), "\n",
    "  Experiment 1: Results Summary\n",
    strrep("=", 60), "\n\n", sep = "")

cat("--------------- Core DV: Conjunction Fallacy (Binary Logistic Regression) ---------------\n")
cat(sprintf("  Full Model McFadden's pseudo-R² = %.4f\n\n", mcfadden_R2_full))

cat("--- CF rates by cell ---\n")
print(dv_desc %>% dplyr::select(Prime, Relevance, n, CF_rate, SE))

cat("\n--- Likelihood Ratio Tests for Each Effect ---\n")
dv_results <- data.frame(
  Effect     = c("Prime (overall, 2 df)", "Relevance (1 df)", "Prime x Relevance (2 df)"),
  Chi_sq     = round(c(
    safe_lr(lr_prime_all, "Deviance"),
    safe_lr(lr_relevance, "Deviance"),
    safe_lr(lr_interact,  "Deviance")), 4),
  p_value    = summary_p(c(p_prime, p_relevance, p_interact)),
  check.names = FALSE
)
print(dv_results, row.names = FALSE)

tests1 <- factor_tests(null_model, logit_main, logit_full, logit_noprime, logit_norel,
                       c("Prime", "Relevance"))
report1 <- model_report("2-4", "Q1.5", "B vs A", "Control, low relevance",
                        logit_full, tests1, logit_main)
save_results(1,
  list(
    Descriptive_stats = as.data.frame(dv_desc),
    Effects = dv_results,
    Q4_Selection_Rate = as.data.frame(q4_rate)
  ),
  list(report1),
  list(Sample_flow = flow_table(data_raw, data_clean),
       Q3_recognition = recognition)
)

# Experiment 2

data_raw <- read_experiment(2)
data_clean <- clean_experiment(data_raw)

cat("\n========== Experiment 2 Cleaning Results ==========\n")
cat("Raw rows:", nrow(data_raw), "-> Cleaned rows:", nrow(data_clean), "\n")
cat("Excluded rows:", nrow(data_raw) - nrow(data_clean), "\n\n")

data_clean <- data_clean %>%
  mutate(
    Context = case_when(
      Group %in% c("g1", "g3") ~ "NoContext",
      Group %in% c("g2", "g4") ~ "WithContext"
    ) %>% factor(levels = c("NoContext", "WithContext")),
    Q_Space = case_when(
      Group %in% c("g1", "g2") ~ "Consistent",
      Group %in% c("g3", "g4") ~ "Inconsistent"
    ) %>% factor(levels = c("Consistent", "Inconsistent"))
  )

cat("Sample sizes per group:\n")
print(table(data_clean$Context, data_clean$Q_Space, dnn = c("Context", "Q_Space")))

cat("\n", strrep("=", 50), "\n",
    "  Experiment 2 - DV1: Informativity Check (Ordinal Logistic Regression)\n",
    strrep("=", 50), "\n\n", sep = "")

data_clean <- data_clean %>%
  mutate(Q1_ord = factor(Q1_Response, levels = 1:7, ordered = TRUE))

cat("========== Descriptive Statistics (Context x Q_Space) ==========\n")
dv1_desc <- data_clean %>%
  group_by(Context, Q_Space) %>%
  summarise(
    n     = n(),
    M     = round(mean(Q1_Response, na.rm = TRUE), 2),
    SD    = round(sd(Q1_Response, na.rm = TRUE), 2),
    Mdn   = median(Q1_Response, na.rm = TRUE),
    Min   = min(Q1_Response, na.rm = TRUE),
    Max   = max(Q1_Response, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  mutate(`M ± SD` = paste0(M, " ± ", SD))
print(dv1_desc)

cat("\n========== Frequency Distribution by Level (Context x Q_Space x Q1) ==========\n")
dv1_freq <- data_clean %>%
  count(Context, Q_Space, Q1_ord, name = "freq") %>%
  group_by(Context, Q_Space) %>%
  mutate(pct = round(freq / sum(freq) * 100, 2)) %>%
  ungroup()
print(as.data.frame(dv1_freq))

cat("\n========== Ordinal Logistic Regression: Q1_ord ~ Context * Q_Space ==========\n")

dv1_model_full <- MASS::polr(Q1_ord ~ Context * Q_Space,
                        data = data_clean,
                        method = "logistic",
                        Hess = TRUE)

cat("--- Full Model Summary ---\n")

show_ordinal(dv1_model_full)

cat("\n========== Overall Likelihood Ratio Test (vs Null Model) ==========\n")
dv1_null <- MASS::polr(Q1_ord ~ 1, data = data_clean, method = "logistic", Hess = TRUE)
dv1_lr_full <- anova(dv1_null, dv1_model_full)
print(dv1_lr_full)

mcfadden_R2_dv1 <- 1 - (dv1_model_full$deviance / dv1_null$deviance)
cat(sprintf("\nMcFadden's pseudo-R² = %.4f\n", mcfadden_R2_dv1))

cat("\n========== Likelihood Ratio Tests for Each Effect (Type II Nested Models) ==========\n")

dv1_main <- MASS::polr(Q1_ord ~ Context + Q_Space,
                  data = data_clean, method = "logistic", Hess = TRUE)

dv1_lr_interact <- anova(dv1_main, dv1_model_full)
cat("--- Context x Q_Space Interaction ---\n")
print(dv1_lr_interact)

dv1_qspace_only <- MASS::polr(Q1_ord ~ Q_Space, data = data_clean, method = "logistic", Hess = TRUE)
dv1_lr_context <- anova(dv1_qspace_only, dv1_main)
cat("\n--- Context Main Effect ---\n")
print(dv1_lr_context)

dv1_context_only <- MASS::polr(Q1_ord ~ Context, data = data_clean, method = "logistic", Hess = TRUE)
dv1_lr_qspace <- anova(dv1_context_only, dv1_main)
cat("\n--- Q_Space Main Effect ---\n")
print(dv1_lr_qspace)

p_dv1_context    <- safe_lr(dv1_lr_context,  "Pr(Chi)")
p_dv1_qspace     <- safe_lr(dv1_lr_qspace,   "Pr(Chi)")
p_dv1_interact   <- safe_lr(dv1_lr_interact, "Pr(Chi)")
chisq_dv1_context  <- safe_lr(dv1_lr_context,  "LR stat.")
chisq_dv1_qspace   <- safe_lr(dv1_lr_qspace,   "LR stat.")
chisq_dv1_interact <- safe_lr(dv1_lr_interact, "LR stat.")

cat("\n", strrep("=", 50), "\n",
    "  Experiment 2 - DV2: Conjunction Fallacy Ranking (C before A = CF)\n",
    strrep("=", 50), "\n\n", sep = "")

data_clean <- data_clean %>%
  mutate(
    CF_error = if_else(Q2_Response_RC < Q2_Response_RA, 1L, 0L)
  )

cat("========== Descriptive Statistics: CF Rate (Context x Q_Space) ==========\n")
dv2_desc <- data_clean %>%
  group_by(Context, Q_Space) %>%
  summarise(
    n            = n(),
    CF_freq      = sum(CF_error),
    CF_rate      = round(mean(CF_error), 4),
    SE           = round(sqrt(CF_rate * (1 - CF_rate) / n), 4),
    .groups      = "drop"
  )
print(dv2_desc)

cat("\n========== Mean Rank per Option (Context x Q_Space x Option) ==========\n")
data_long <- data_clean %>%
  pivot_longer(
    cols      = c(Q2_Response_RA, Q2_Response_RB, Q2_Response_RC),
    names_to  = "Option",
    values_to = "Rank"
  ) %>%
  mutate(Option = case_when(
    Option == "Q2_Response_RA" ~ "OptionA",
    Option == "Q2_Response_RB" ~ "OptionB",
    Option == "Q2_Response_RC" ~ "OptionC"
  ) %>% factor(levels = c("OptionA", "OptionB", "OptionC")))

mean_rank_tbl <- data_long %>%
  group_by(Context, Q_Space, Option) %>%
  summarise(mean_rank = round(mean(Rank, na.rm = TRUE), 2), .groups = "drop") %>%
  pivot_wider(names_from = Option, values_from = mean_rank)
print(mean_rank_tbl)

cat("\n========== Top-1 Rate % (Context x Q_Space x Option) ==========\n")
top1_pct <- data_long %>%
  filter(Rank == 1) %>%
  count(Context, Q_Space, Option, name = "freq") %>%
  group_by(Context, Q_Space) %>%
  mutate(top1_rate = round(freq / sum(freq) * 100, 2)) %>%
  dplyr::select(-freq) %>%
  pivot_wider(names_from = Option, values_from = top1_rate, values_fill = 0)
print(top1_pct)

cat("\n========== Logistic Regression: CF_error ~ Context * Q_Space ==========\n")

logit_model <- glm(CF_error ~ Context * Q_Space,
                   family = binomial(link = "logit"),
                   data = data_clean)

cat("--- Model Summary ---\n")
print(summary(logit_model))

cat("\n========== Odds Ratio (OR) and 95% CI ==========\n")
print(model_terms(logit_model), row.names = FALSE)

cat("\n========== Overall Likelihood Ratio Test (vs Null Model) ==========\n")
null_model <- glm(CF_error ~ 1, family = binomial, data = data_clean)
lr_test <- anova(null_model, logit_model, test = "Chisq")
print(lr_test)

mcfadden_R2 <- 1 - (logit_model$deviance / null_model$deviance)
cat(sprintf("\nMcFadden's pseudo-R² = %.4f\n", mcfadden_R2))

main_effects_model <- glm(CF_error ~ Context + Q_Space,
                          family = binomial, data = data_clean)
cat("\n========== Main-Effects Model vs Full Model (Interaction Test) ==========\n")
interact_test <- anova(main_effects_model, logit_model, test = "Chisq")
print(interact_test)

cat("\n", strrep("=", 60), "\n",
    "  Experiment 2: Results Summary\n",
    strrep("=", 60), "\n\n", sep = "")

cat("--------------- DV1: Informativity Check (Ordinal Logistic Regression) ---------------\n")
cat(sprintf("  McFadden's pseudo-R² = %.4f\n\n", mcfadden_R2_dv1))
dv1_results <- data.frame(
  Effect     = c("Context (NoContext/WithContext)", "Q_Space (Consistent/Inconsistent)", "Context x Q_Space"),
  Chi_sq     = round(c(chisq_dv1_context, chisq_dv1_qspace, chisq_dv1_interact), 4),
  p_value    = summary_p(c(p_dv1_context, p_dv1_qspace, p_dv1_interact)),
  check.names = FALSE
)
print(dv1_results, row.names = FALSE)

cat("\n--------------- DV2: Conjunction Fallacy (Binary Logistic Regression) ---------------\n")
dv2_results <- data.frame(
  Metric = c(
    paste0("CF rates by cell: ",
           paste(sprintf("%s x %s = %.2f", dv2_desc$Context, dv2_desc$Q_Space, dv2_desc$CF_rate),
                 collapse = ", ")),
    "McFadden's pseudo-R²",
    "LRT χ² (full vs null)",
    "LRT p-value",
    "Interaction χ² (full vs main effects)",
    "Interaction p-value"
  ),
  Value = c(
    "",
    round(mcfadden_R2, 4),
    round(lr_test$Deviance[2], 4),
    summary_p(lr_test$`Pr(>Chi)`[2]),
    round(interact_test$Deviance[2], 4),
    summary_p(interact_test$`Pr(>Chi)`[2])
  )
)
print(dv2_results, row.names = FALSE)

ref2 <- "No context, consistent"
report21 <- model_report("5-6", "Q2.1", "Ordered 1-7", ref2, dv1_model_full,
    factor_tests(dv1_null, dv1_main, dv1_model_full, dv1_qspace_only, dv1_context_only,
                 c("Context", "Question space")), dv1_main)
report22 <- model_report("7-9", "Q2.2", "C ranked before A", ref2, logit_model,
    bind_rows(compare_models(null_model, logit_model, "Full vs null"),
              compare_models(main_effects_model, logit_model, "Interaction")))

save_results(2,
  list(
    DV1_Descriptive = as.data.frame(dv1_desc),
    DV1_Frequency = as.data.frame(dv1_freq),
    DV1_Effects = dv1_results,
    DV2_Descriptive = as.data.frame(dv2_desc),
    DV2_Mean_Ranks = as.data.frame(mean_rank_tbl),
    DV2_Top1_Rate = as.data.frame(top1_pct),
    DV2_Effects = dv2_results
  ),
  list(report21, report22),
  list(Sample_flow = flow_table(data_raw, data_clean))
)

# Experiment 3

data_raw <- read_experiment(3)
data_clean <- clean_experiment(data_raw)

cat("\n========== Experiment 3 Cleaning Results ==========\n")
cat("Raw rows:", nrow(data_raw), "-> Cleaned rows:", nrow(data_clean), "\n")
cat("Excluded rows:", nrow(data_raw) - nrow(data_clean), "\n\n")

data_clean <- data_clean %>%
  mutate(
    Clarity = factor(Group, levels = c("g1", "g2", "g3"),
                     labels = c("Low", "Medium", "High")),
    Clarity_ord = as.integer(factor(Group, levels = c("g1", "g2", "g3")))
  )

cat("\nSample sizes per group:\n")
print(table(data_clean$Clarity, dnn = "Clarity"))

cat("\n", strrep("=", 50), "\n",
    "  Experiment 3 - DV1: Manipulation Check - Informativity Perception (Ordinal Logistic Regression)\n",
    strrep("=", 50), "\n\n", sep = "")

data_clean <- data_clean %>%
  mutate(Q1_ord = factor(Q1_Response, levels = 1:7, ordered = TRUE))

cat("========== Descriptive Statistics (by Clarity) ==========\n")
dv1_desc <- data_clean %>%
  group_by(Clarity) %>%
  summarise(
    n     = n(),
    M     = round(mean(Q1_Response, na.rm = TRUE), 2),
    SD    = round(sd(Q1_Response, na.rm = TRUE), 2),
    Mdn   = median(Q1_Response, na.rm = TRUE),
    IQR   = IQR(Q1_Response, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  mutate(`M ± SD` = paste0(M, " ± ", SD))
print(dv1_desc)

cat("\n========== Frequency Distribution by Level (Clarity x Q1) ==========\n")
dv1_freq <- data_clean %>%
  count(Clarity, Q1_ord, name = "freq") %>%
  group_by(Clarity) %>%
  mutate(pct = round(freq / sum(freq) * 100, 2)) %>%
  ungroup()
print(as.data.frame(dv1_freq))

cat("\n========== Ordinal Logistic Regression: Q1_ord ~ Clarity ==========\n")
dv1_model <- MASS::polr(Q1_ord ~ Clarity, data = data_clean,
                   method = "logistic", Hess = TRUE)
cat("--- Model Summary ---\n")

show_ordinal(dv1_model)
coef_tbl <- coef(summary(dv1_model))[names(coef(dv1_model)), , drop = FALSE]
p_values <- model_terms(dv1_model)$p_value

cat("\n========== Overall Likelihood Ratio Test (vs Null Model) ==========\n")
dv1_null <- MASS::polr(Q1_ord ~ 1, data = data_clean, method = "logistic", Hess = TRUE)
dv1_lr <- anova(dv1_null, dv1_model)
print(dv1_lr)

mcfadden_R2_dv1 <- 1 - (dv1_model$deviance / dv1_null$deviance)
cat(sprintf("\nMcFadden's pseudo-R² = %.4f\n", mcfadden_R2_dv1))

p_dv1_overall   <- safe_lr(dv1_lr, "Pr(Chi)")
chisq_dv1_overall <- safe_lr(dv1_lr, "LR stat.")

cat("\n", strrep("=", 50), "\n",
    "  Experiment 3 - DV2: Conjunction Fallacy (Binary Logistic Regression + Trend Test)\n",
    strrep("=", 50), "\n\n", sep = "")

data_clean <- data_clean %>%
  mutate(CF_error = if_else(Q2_Response == 2, 1L, 0L))

cat("========== Descriptive Statistics: CF Rate (by Clarity) ==========\n")
dv2_desc <- data_clean %>%
  group_by(Clarity) %>%
  summarise(
    n            = n(),
    CF_freq      = sum(CF_error),
    CF_rate      = round(mean(CF_error), 4),
    SE           = round(sqrt(CF_rate * (1 - CF_rate) / n), 4),
    .groups      = "drop"
  )
print(dv2_desc)

cat("\n========== Logistic Regression: CF_error ~ Clarity (Factor) ==========\n")
logit_model <- glm(CF_error ~ Clarity, family = binomial, data = data_clean)
cat("--- Model Summary ---\n")
print(summary(logit_model))

cat("\n========== OR and 95% CI for Each Coefficient ==========\n")
coef_est <- coef(summary(logit_model))
print(model_terms(logit_model), row.names = FALSE)

null_model <- glm(CF_error ~ 1, family = binomial, data = data_clean)
lr_factor <- anova(null_model, logit_model, test = "Chisq")
cat("\n========== Likelihood Ratio Test (Factor Model vs Null Model) ==========\n")
print(lr_factor)
mcfadden_R2_factor <- 1 - (logit_model$deviance / null_model$deviance)

cat("\n========== Logistic Regression: CF_error ~ Clarity_ord (Trend Test) ==========\n")
logit_trend <- glm(CF_error ~ Clarity_ord, family = binomial, data = data_clean)
cat("--- Model Summary ---\n")
print(summary(logit_trend))

trend_coef <- coef(summary(logit_trend))
trend_logOR <- trend_coef["Clarity_ord", "Estimate"]
trend_se    <- trend_coef["Clarity_ord", "Std. Error"]
trend_OR    <- exp(trend_logOR)
trend_CI_l  <- exp(trend_logOR - 1.96 * trend_se)
trend_CI_u  <- exp(trend_logOR + 1.96 * trend_se)
trend_z     <- trend_coef["Clarity_ord", "z value"]
trend_p     <- trend_coef["Clarity_ord", "Pr(>|z|)"]

cat(sprintf("\nTrend OR (per one-level increase in clarity) = %.4f,  95%% CI = [%.4f, %.4f],  z = %+.3f,  p = %.5g\n",
            trend_OR, trend_CI_l, trend_CI_u, trend_z, trend_p))

lr_trend <- anova(null_model, logit_trend, test = "Chisq")
cat("\n========== Likelihood Ratio Test (Trend Model vs Null Model) ==========\n")
print(lr_trend)
mcfadden_R2_trend <- 1 - (logit_trend$deviance / null_model$deviance)

cat("\n========== Trend vs Factor (Deviation-from-Linearity Test) ==========\n")
lr_compare <- anova(logit_trend, logit_model, test = "Chisq")
print(lr_compare)

cat("\n", strrep("=", 60), "\n",
    "  Experiment 3: Results Summary\n",
    strrep("=", 60), "\n\n", sep = "")

cat("--------------- DV1: Manipulation Check (Ordinal Logistic Regression) ---------------\n")
cat(sprintf("  McFadden's pseudo-R² = %.4f\n", mcfadden_R2_dv1))
cat(sprintf("  Likelihood Ratio Test: χ² = %.3f,  p = %.5g\n\n", chisq_dv1_overall, p_dv1_overall))
dv1_results <- data.frame(
  Comparison = c("ClarityMedium vs ClarityLow", "ClarityHigh vs ClarityLow"),
  OR         = round(exp(coef_tbl[1:2, "Value"]), 4),
  CI_lower   = round(exp(coef_tbl[1:2, "Value"] - 1.96 * coef_tbl[1:2, "Std. Error"]), 4),
  CI_upper   = round(exp(coef_tbl[1:2, "Value"] + 1.96 * coef_tbl[1:2, "Std. Error"]), 4),
  p_value    = summary_p(p_values[1:2]),
  check.names = FALSE
)
print(dv1_results, row.names = FALSE)

cat("\n--------------- DV2: Conjunction Fallacy (Binary Logistic Regression) ---------------\n")
cat(sprintf("  Factor Model McFadden's pseudo-R² = %.4f\n", mcfadden_R2_factor))
cat(sprintf("  Trend Model McFadden's pseudo-R² = %.4f\n\n", mcfadden_R2_trend))

dv2_factor_results <- data.frame(
  Comparison = c("ClarityMedium vs ClarityLow", "ClarityHigh vs ClarityLow"),
  OR         = round(exp(coef_est[2:3, "Estimate"]), 4),
  CI_lower   = round(exp(coef_est[2:3, "Estimate"] - 1.96 * coef_est[2:3, "Std. Error"]), 4),
  CI_upper   = round(exp(coef_est[2:3, "Estimate"] + 1.96 * coef_est[2:3, "Std. Error"]), 4),
  p_value    = summary_p(coef_est[2:3, "Pr(>|z|)"]),
  check.names = FALSE
)
cat("--- Factor Model by Level ---\n")
print(dv2_factor_results, row.names = FALSE)

cat(sprintf("\n--- Trend Test ---\n"))
cat(sprintf("  Trend OR (per one-level increase) = %.4f,  95%% CI = [%.4f, %.4f],  p = %.5g\n",
            trend_OR, trend_CI_l, trend_CI_u, trend_p))
cat(sprintf("  Deviation-from-linearity test: χ² = %.3f,  p = %.5g\n",
            lr_compare$Deviance[2], lr_compare$`Pr(>Chi)`[2]))

report31 <- model_report("10-11", "Q3.1", "Ordered 1-7", "Low", dv1_model,
                         compare_models(dv1_null, dv1_model, "Overall rating"))
report32 <- model_report("12-13", "Q3.2", "B vs A", "Low", logit_model,
    bind_rows(compare_models(null_model, logit_model, "Overall choice"),
              compare_models(null_model, logit_trend, "Linear trend (1,2,3)"),
              compare_models(logit_trend, logit_model, "Deviation from linearity")))
report32$Coefficients <- bind_rows(report32$Coefficients,
    data.frame(Tables = "12-13", Outcome = "Q3.2", Coding = "B vs A",
               Reference = "Per level (1,2,3)", N = nrow(data_clean), Model = "Trend",
               Formula = formula_text(logit_trend), model_terms(logit_trend)))
save_results(3,
  list(
    DV1_Descriptive = as.data.frame(dv1_desc),
    DV1_Frequency = as.data.frame(dv1_freq),
    DV1_OR = dv1_results,
    DV2_Descriptive = as.data.frame(dv2_desc),
    DV2_Factor_Model = dv2_factor_results
  ),
  list(report31, report32),
  list(Sample_flow = flow_table(data_raw, data_clean))
)

# Experiment 4

data_raw <- read_experiment(4)
data_clean <- clean_experiment(data_raw)

data_clean <- data_clean %>%
  mutate(
    Response_raw = case_when(
      Group == "g1" ~ Q1_Response,
      Group == "g2" ~ Q2_Response
    ),
    CF_error = case_when(
      Response_raw == 1 ~ 0,
      Response_raw == 2 ~ 1
    ),
    Clarity = factor(Group, levels = c("g1", "g2"),
                     labels = c("Unclear", "Clear"))
  )

cat("\n", strrep("=", 50), "\n",
    "  Experiment 4: Dice Conjunction Fallacy - Descriptive Statistics\n",
    strrep("=", 50), "\n\n", sep = "")

desc_stats <- data_clean %>%
  group_by(Clarity) %>%
  summarise(
    n        = n(),
    CF_freq  = sum(CF_error),
    CF_rate  = round(mean(CF_error), 4),
    SE       = round(sqrt(CF_rate * (1 - CF_rate) / n), 4),
    .groups  = "drop"
  )
print(desc_stats)

cat("\n--- Correct-response rate (no CF) ---\n")
desc_stats %>%
  mutate(Correct_rate = 1 - CF_rate, SE_correct = SE) %>%
  dplyr::select(Clarity, n, Correct_rate, SE_correct) %>%
  print()

cat("\n", strrep("=", 50), "\n",
    "  Experiment 4: Logistic Regression Analysis\n",
    strrep("=", 50), "\n\n", sep = "")

logit_model <- glm(CF_error ~ Clarity,
                   family = binomial(link = "logit"),
                   data = data_clean)

cat("========== Model Summary ==========\n")
print(summary(logit_model))

cat("\n========== Odds Ratio (OR) and 95% CI ==========\n")

coef_est <- coef(summary(logit_model))
log_OR   <- coef_est["ClarityClear", "Estimate"]
se_logOR <- coef_est["ClarityClear", "Std. Error"]

OR       <- exp(log_OR)
OR_CI_lower <- exp(log_OR - 1.96 * se_logOR)
OR_CI_upper <- exp(log_OR + 1.96 * se_logOR)

cat(sprintf("OR (Clear vs Unclear) = %.4f\n", OR))
cat(sprintf("95%% CI = [%.4f, %.4f]\n", OR_CI_lower, OR_CI_upper))

cat("\n========== Overall Likelihood Ratio Test (vs Null Model) ==========\n")
null_model <- glm(CF_error ~ 1, family = binomial, data = data_clean)
lr_test <- anova(null_model, logit_model, test = "Chisq")
print(lr_test)

null_deviance <- null_model$deviance
model_deviance <- logit_model$deviance
mcfadden_R2 <- 1 - (model_deviance / null_deviance)
cat(sprintf("\nMcFadden's pseudo-R² = %.4f\n", mcfadden_R2))

cat("\n", strrep("=", 50), "\n",
    "  Experiment 4: Results Summary\n",
    strrep("=", 50), "\n\n", sep = "")

results_summary <- data.frame(
  Metric = c(
    "CF rate (Unclear)",
    "CF rate (Clear)",
    "Logistic coefficient (log-OR)",
    "OR (Clear vs Unclear)",
    "OR 95% CI lower",
    "OR 95% CI upper",
    "LRT χ²",
    "LRT p-value",
    "McFadden's pseudo-R²"
  ),
  Value = c(
    round(desc_stats$CF_rate[desc_stats$Clarity == "Unclear"], 4),
    round(desc_stats$CF_rate[desc_stats$Clarity == "Clear"], 4),
    round(log_OR, 4),
    round(OR, 4),
    round(OR_CI_lower, 4),
    round(OR_CI_upper, 4),
    round(lr_test$Deviance[2], 4),
    summary_p(lr_test$`Pr(>Chi)`[2]),
    round(mcfadden_R2, 4)
  )
)
print(results_summary, row.names = FALSE)

report4 <- model_report("14-16", "Q4.1/Q4.2", "B vs A", "Unclear", logit_model,
                        compare_models(null_model, logit_model, "Clear vs unclear"))

save_results(4,
  list(
    Descriptive_stats = as.data.frame(desc_stats),
    Results_summary = results_summary
  ),
  list(report4),
  list(Sample_flow = flow_table(data_raw, data_clean))
)

# Experiment 5

data_raw <- read_experiment(5)
data_clean <- clean_experiment(data_raw)

cat("\n========== Experiment 5 Cleaning Results ==========\n")
cat("Raw rows:", nrow(data_raw), "-> Cleaned rows:", nrow(data_clean), "\n")
cat("Excluded rows:", nrow(data_raw) - nrow(data_clean), "\n\n")

data_clean <- data_clean %>%
  mutate(
    Clarity = case_when(
      Group %in% c("g1", "g2") ~ "HighClarity",
      Group %in% c("g3", "g4") ~ "LowClarity"
    ) %>% factor(levels = c("LowClarity", "HighClarity")),
    Rep = case_when(
      Group %in% c("g1", "g3") ~ "HighRep",
      Group %in% c("g2", "g4") ~ "LowRep"
    ) %>% factor(levels = c("LowRep", "HighRep"))
  )

cat("Sample sizes per group:\n")
print(table(data_clean$Clarity, data_clean$Rep, dnn = c("Clarity", "Rep")))

cat("\n", strrep("=", 50), "\n",
    "  Experiment 5 - DV1: Conjunction Fallacy (Binary Logistic Regression)\n",
    strrep("=", 50), "\n\n", sep = "")

data_clean <- data_clean %>%
  mutate(CF_error = if_else(Q1_Response %in% c(2, 3), 1L, 0L))

cat("========== Descriptive Statistics: CF Rate (Clarity x Rep) ==========\n")
dv1_desc <- data_clean %>%
  group_by(Clarity, Rep) %>%
  summarise(
    n            = n(),
    CF_freq      = sum(CF_error),
    CF_rate      = round(mean(CF_error), 4),
    SE           = round(sqrt(CF_rate * (1 - CF_rate) / n), 4),
    .groups      = "drop"
  )
print(dv1_desc)

cat("\n========== Frequency Distribution by Option (Clarity x Rep x Q1) ==========\n")
q1_freq <- data_clean %>%
  count(Clarity, Rep, Q1_Response, name = "freq") %>%
  group_by(Clarity, Rep) %>%
  mutate(pct = round(freq / sum(freq) * 100, 2)) %>%
  ungroup()
print(as.data.frame(q1_freq))

cat("\n========== Logistic Regression: CF_error ~ Clarity * Rep ==========\n")
logit_full <- glm(CF_error ~ Clarity * Rep, family = binomial, data = data_clean)
cat("--- Full Model Summary ---\n")
print(summary(logit_full))

cat("\n========== OR and 95% CI for Each Coefficient ==========\n")
print(model_terms(logit_full), row.names = FALSE)

null_model <- glm(CF_error ~ 1, family = binomial, data = data_clean)
lr_full <- anova(null_model, logit_full, test = "Chisq")
cat("\n========== Likelihood Ratio Test (Full Model vs Null Model) ==========\n")
print(lr_full)
mcfadden_R2_dv1 <- 1 - (logit_full$deviance / null_model$deviance)
cat(sprintf("McFadden's pseudo-R² = %.4f\n", mcfadden_R2_dv1))

logit_main <- glm(CF_error ~ Clarity + Rep, family = binomial, data = data_clean)
lr_interact <- anova(logit_main, logit_full, test = "Chisq")
cat("\n========== Interaction Test (Full vs Main Effects) ==========\n")
print(lr_interact)

logit_without_clarity <- glm(CF_error ~ Rep, family = binomial, data = data_clean)
lr_clarity <- anova(logit_without_clarity, logit_main, test = "Chisq")
cat("\n========== Clarity Main-Effect Test ==========\n")
print(lr_clarity)

logit_without_rep <- glm(CF_error ~ Clarity, family = binomial, data = data_clean)
lr_rep <- anova(logit_without_rep, logit_main, test = "Chisq")
cat("\n========== Rep Main-Effect Test ==========\n")
print(lr_rep)

p_dv1_clarity  <- safe_lr(lr_clarity,  "Pr(>Chi)")
p_dv1_rep      <- safe_lr(lr_rep,      "Pr(>Chi)")
p_dv1_interact <- safe_lr(lr_interact, "Pr(>Chi)")
chisq_dv1_clarity  <- safe_lr(lr_clarity,  "Deviance")
chisq_dv1_rep      <- safe_lr(lr_rep,      "Deviance")
chisq_dv1_interact <- safe_lr(lr_interact, "Deviance")

cat("\n", strrep("=", 50), "\n",
    "  Experiment 5 - DV2: Clarity Manipulation Check (Ordinal Logistic Regression)\n",
    strrep("=", 50), "\n\n", sep = "")

data_clean <- data_clean %>%
  mutate(Q2_ord = factor(Q2_Response, levels = 1:7, ordered = TRUE))

cat("========== Descriptive Statistics (Clarity x Rep) ==========\n")
dv2_desc <- data_clean %>%
  group_by(Clarity, Rep) %>%
  summarise(
    n     = n(),
    M     = round(mean(Q2_Response, na.rm = TRUE), 2),
    SD    = round(sd(Q2_Response, na.rm = TRUE), 2),
    Mdn   = median(Q2_Response, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  mutate(`M ± SD` = paste0(M, " ± ", SD))
print(dv2_desc)

cat("\n========== Frequency Distribution by Level (Clarity x Rep x Q2) ==========\n")
dv2_freq <- data_clean %>%
  count(Clarity, Rep, Q2_ord, name = "freq") %>%
  group_by(Clarity, Rep) %>%
  mutate(pct = round(freq / sum(freq) * 100, 2)) %>%
  ungroup()
print(as.data.frame(dv2_freq))

cat("\n========== Ordinal Logistic Regression: Q2_ord ~ Clarity * Rep ==========\n")
dv2_model_full <- MASS::polr(Q2_ord ~ Clarity * Rep, data = data_clean,
                        method = "logistic", Hess = TRUE)
cat("--- Full Model Summary ---\n")

show_ordinal(dv2_model_full)

cat("\n========== Overall Likelihood Ratio Test (vs Null Model) ==========\n")
dv2_null <- MASS::polr(Q2_ord ~ 1, data = data_clean, method = "logistic", Hess = TRUE)
dv2_lr_full <- anova(dv2_null, dv2_model_full)
print(dv2_lr_full)
mcfadden_R2_dv2 <- 1 - (dv2_model_full$deviance / dv2_null$deviance)
cat(sprintf("\nMcFadden's pseudo-R² = %.4f\n", mcfadden_R2_dv2))

cat("\n========== Likelihood Ratio Tests for Each Effect ==========\n")
dv2_main <- MASS::polr(Q2_ord ~ Clarity + Rep, data = data_clean, method = "logistic", Hess = TRUE)
dv2_lr_interact <- anova(dv2_main, dv2_model_full)
cat("--- Clarity x Rep Interaction ---\n")
print(dv2_lr_interact)

dv2_rep_only <- MASS::polr(Q2_ord ~ Rep, data = data_clean, method = "logistic", Hess = TRUE)
dv2_lr_clarity <- anova(dv2_rep_only, dv2_main)
cat("\n--- Clarity Main Effect ---\n")
print(dv2_lr_clarity)

dv2_clarity_only <- MASS::polr(Q2_ord ~ Clarity, data = data_clean, method = "logistic", Hess = TRUE)
dv2_lr_rep <- anova(dv2_clarity_only, dv2_main)
cat("\n--- Rep Main Effect ---\n")
print(dv2_lr_rep)

p_dv2_clarity  <- safe_lr(dv2_lr_clarity,  "Pr(Chi)")
p_dv2_rep      <- safe_lr(dv2_lr_rep,      "Pr(Chi)")
p_dv2_interact <- safe_lr(dv2_lr_interact, "Pr(Chi)")
chisq_dv2_clarity  <- safe_lr(dv2_lr_clarity,  "LR stat.")
chisq_dv2_rep      <- safe_lr(dv2_lr_rep,      "LR stat.")
chisq_dv2_interact <- safe_lr(dv2_lr_interact, "LR stat.")

cat("\n", strrep("=", 50), "\n",
    "  Experiment 5 - DV3: Representativeness Manipulation Check (Ordinal Logistic Regression)\n",
    strrep("=", 50), "\n\n", sep = "")

data_clean <- data_clean %>%
  mutate(Q3_ord = factor(Q3_Response, levels = 1:7, ordered = TRUE))

cat("========== Descriptive Statistics (Clarity x Rep) ==========\n")
dv3_desc <- data_clean %>%
  group_by(Clarity, Rep) %>%
  summarise(
    n     = n(),
    M     = round(mean(Q3_Response, na.rm = TRUE), 2),
    SD    = round(sd(Q3_Response, na.rm = TRUE), 2),
    Mdn   = median(Q3_Response, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  mutate(`M ± SD` = paste0(M, " ± ", SD))
print(dv3_desc)

cat("\n========== Frequency Distribution by Level (Clarity x Rep x Q3) ==========\n")
dv3_freq <- data_clean %>%
  count(Clarity, Rep, Q3_ord, name = "freq") %>%
  group_by(Clarity, Rep) %>%
  mutate(pct = round(freq / sum(freq) * 100, 2)) %>%
  ungroup()
print(as.data.frame(dv3_freq))

cat("\n========== Ordinal Logistic Regression: Q3_ord ~ Clarity * Rep ==========\n")
dv3_model_full <- MASS::polr(Q3_ord ~ Clarity * Rep, data = data_clean,
                        method = "logistic", Hess = TRUE)
cat("--- Full Model Summary ---\n")

show_ordinal(dv3_model_full)

cat("\n========== Overall Likelihood Ratio Test (vs Null Model) ==========\n")
dv3_null <- MASS::polr(Q3_ord ~ 1, data = data_clean, method = "logistic", Hess = TRUE)
dv3_lr_full <- anova(dv3_null, dv3_model_full)
print(dv3_lr_full)
mcfadden_R2_dv3 <- 1 - (dv3_model_full$deviance / dv3_null$deviance)
cat(sprintf("\nMcFadden's pseudo-R² = %.4f\n", mcfadden_R2_dv3))

cat("\n========== Likelihood Ratio Tests for Each Effect ==========\n")
dv3_main <- MASS::polr(Q3_ord ~ Clarity + Rep, data = data_clean, method = "logistic", Hess = TRUE)
dv3_lr_interact <- anova(dv3_main, dv3_model_full)
cat("--- Clarity x Rep Interaction ---\n")
print(dv3_lr_interact)

dv3_rep_only <- MASS::polr(Q3_ord ~ Rep, data = data_clean, method = "logistic", Hess = TRUE)
dv3_lr_clarity <- anova(dv3_rep_only, dv3_main)
cat("\n--- Clarity Main Effect ---\n")
print(dv3_lr_clarity)

dv3_clarity_only <- MASS::polr(Q3_ord ~ Clarity, data = data_clean, method = "logistic", Hess = TRUE)
dv3_lr_rep <- anova(dv3_clarity_only, dv3_main)
cat("\n--- Rep Main Effect ---\n")
print(dv3_lr_rep)

p_dv3_clarity  <- safe_lr(dv3_lr_clarity,  "Pr(Chi)")
p_dv3_rep      <- safe_lr(dv3_lr_rep,      "Pr(Chi)")
p_dv3_interact <- safe_lr(dv3_lr_interact, "Pr(Chi)")
chisq_dv3_clarity  <- safe_lr(dv3_lr_clarity,  "LR stat.")
chisq_dv3_rep      <- safe_lr(dv3_lr_rep,      "LR stat.")
chisq_dv3_interact <- safe_lr(dv3_lr_interact, "LR stat.")

cat("\n", strrep("=", 60), "\n",
    "  Experiment 5: Results Summary\n",
    strrep("=", 60), "\n\n", sep = "")

cat("--------------- DV1: Conjunction Fallacy (Binary Logistic Regression) ---------------\n")
cat(sprintf("  McFadden's pseudo-R² = %.4f\n", mcfadden_R2_dv1))
dv1_results <- data.frame(
  Effect     = c("Clarity (LowClarity/HighClarity)", "Rep (LowRep/HighRep)", "Clarity x Rep"),
  Chi_sq     = round(c(chisq_dv1_clarity, chisq_dv1_rep, chisq_dv1_interact), 4),
  p_value    = summary_p(c(p_dv1_clarity, p_dv1_rep, p_dv1_interact)),
  check.names = FALSE
)
cat("\nCF rates by cell:\n")
print(dv1_desc %>% dplyr::select(Clarity, Rep, n, CF_rate, SE))
cat("\n")
print(dv1_results, row.names = FALSE)

cat("\n--------------- DV2: Clarity Manipulation Check (Ordinal Logistic Regression) ---------------\n")
cat(sprintf("  McFadden's pseudo-R² = %.4f\n\n", mcfadden_R2_dv2))
dv2_results <- data.frame(
  Effect     = c("Clarity (LowClarity/HighClarity)", "Rep (LowRep/HighRep)", "Clarity x Rep"),
  Chi_sq     = round(c(chisq_dv2_clarity, chisq_dv2_rep, chisq_dv2_interact), 4),
  p_value    = summary_p(c(p_dv2_clarity, p_dv2_rep, p_dv2_interact)),
  check.names = FALSE
)
print(dv2_results, row.names = FALSE)

cat("\n--------------- DV3: Representativeness Manipulation Check (Ordinal Logistic Regression) ---------------\n")
cat(sprintf("  McFadden's pseudo-R² = %.4f\n\n", mcfadden_R2_dv3))
dv3_results <- data.frame(
  Effect     = c("Clarity (LowClarity/HighClarity)", "Rep (LowRep/HighRep)", "Clarity x Rep"),
  Chi_sq     = round(c(chisq_dv3_clarity, chisq_dv3_rep, chisq_dv3_interact), 4),
  p_value    = summary_p(c(p_dv3_clarity, p_dv3_rep, p_dv3_interact)),
  check.names = FALSE
)
print(dv3_results, row.names = FALSE)

ref5 <- "Low clarity, low representativeness"
effects5 <- c("Clarity", "Representativeness")
report51 <- model_report("17-19", "Q5.1", "B or C vs A", ref5, logit_full,
    factor_tests(null_model, logit_main, logit_full, logit_without_clarity, logit_without_rep, effects5),
    logit_main)
report52 <- model_report("20-21", "Q5.2", "Ordered 1-7", ref5, dv2_model_full,
    factor_tests(dv2_null, dv2_main, dv2_model_full, dv2_rep_only, dv2_clarity_only, effects5),
    dv2_main)
report53 <- model_report("22-23", "Q5.3", "Ordered 1-7", ref5, dv3_model_full,
    factor_tests(dv3_null, dv3_main, dv3_model_full, dv3_rep_only, dv3_clarity_only, effects5),
    dv3_main)
save_results(5,
  list(
    DV1_Descriptive = as.data.frame(dv1_desc),
    DV1_Effects = dv1_results,
    DV2_Descriptive = as.data.frame(dv2_desc),
    DV2_Effects = dv2_results,
    DV3_Descriptive = as.data.frame(dv3_desc),
    DV3_Effects = dv3_results
  ),
  list(report51, report52, report53),
  list(Sample_flow = flow_table(data_raw, data_clean),
       Q1_options = q1_freq)
)
