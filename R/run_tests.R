#!/usr/bin/env Rscript

.runner_file <- function() {
  args <- commandArgs(FALSE)
  hit <- grep("^--file=", args, value = TRUE)
  if (length(hit)) return(normalizePath(sub("^--file=", "", hit[[1L]]), mustWork = FALSE))
  normalizePath(getwd(), mustWork = FALSE)
}

script_dir <- dirname(.runner_file())
root <- dirname(script_dir)
engine <- file.path(script_dir, "log_checker.R")
if (!file.exists(engine)) stop("Cannot find R/log_checker.R.", call. = FALSE)
source(engine)
check_dependencies(include_testthat = TRUE)

Sys.setenv(LOG_CHECKER_ROOT = root)
suppressMessages(library(testthat))

cat("============================================================\n")
cat("SAS Log Checker Review Tool - automated test suite\n")
cat("============================================================\n\n")

results <- testthat::test_dir(
  file.path(root, "tests", "testthat"),
  reporter = "progress",
  stop_on_failure = FALSE
)
summary <- as.data.frame(results)
passed <- sum(summary$passed)
failed <- sum(summary$failed)
if ("error" %in% names(summary)) failed <- failed + sum(summary$error)
warnings <- sum(summary$warning)
test_files <- length(list.files(
  file.path(root, "tests", "testthat"),
  pattern = "^test-.*\\.R$"
))

cat("\n============================================================\n")
cat(sprintf(
  "RESULT: %d passed, %d failed, %d warnings (%d test files)\n",
  passed, failed, warnings, test_files
))
cat("============================================================\n")
quit(status = if (failed > 0L) 1L else 0L)
