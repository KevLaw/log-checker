#!/usr/bin/env Rscript

.runner_file <- function() {
  args <- commandArgs(FALSE)
  hit <- grep("^--file=", args, value = TRUE)
  if (length(hit)) return(normalizePath(sub("^--file=", "", hit[[1L]]), mustWork = FALSE))
  if (!is.null(sys.frame(1)$ofile)) return(normalizePath(sys.frame(1)$ofile, mustWork = FALSE))
  normalizePath(getwd(), mustWork = FALSE)
}

script_dir <- dirname(.runner_file())
engine <- file.path(script_dir, "log_checker.R")
if (!file.exists(engine)) stop("Cannot find R/log_checker.R.", call. = FALSE)
source(engine)
root <- log_checker_root(script_dir)

.stdin_connection <- if (!interactive()) file("stdin", open = "r") else NULL
if (!is.null(.stdin_connection)) on.exit(close(.stdin_connection), add = TRUE)

ask_line <- function(prompt) {
  if (interactive()) return(readline(prompt))
  cat(prompt)
  value <- tryCatch(
    readLines(.stdin_connection, n = 1L, warn = FALSE),
    error = function(error) character()
  )
  if (length(value)) value[[1L]] else ""
}

say <- function(...) cat(..., "\n", sep = "")

run_one <- function(source_folder) {
  source_folder <- clean_input_path(source_folder)
  if (!nzchar(source_folder)) return(list(cancelled = TRUE, status = 0L))
  result <- tryCatch(
    execute_log_check(
      source_folder,
      root = root,
      progress = TRUE,
      console = TRUE
    ),
    error = function(error) {
      say("\nFATAL TOOL ERROR")
      say("----------------")
      say(conditionMessage(error))
      say("No completed output pair was produced.")
      NULL
    }
  )
  if (is.null(result)) return(list(cancelled = FALSE, status = 2L))
  list(cancelled = FALSE, status = run_exit_code(result), run = result)
}

arguments <- commandArgs(trailingOnly = TRUE)
if (length(arguments)) {
  outcome <- run_one(arguments[[1L]])
  if (!interactive()) quit(status = outcome$status)
}

last_status <- 0L
repeat {
  say("============================================================")
  say("SAS Log Checker Review Tool")
  say("============================================================")
  say("Paste or type the folder containing the checker HTML files.")
  say("(Windows backslash paths, network paths, and surrounding quotes are OK.)")
  say("Leave the path blank to quit.")
  say("")
  source_folder <- ask_line("Source folder: ")
  if (!nzchar(clean_input_path(source_folder))) {
    say("\nNo folder entered - exiting.")
    break
  }
  outcome <- run_one(source_folder)
  last_status <- outcome$status
  again <- tolower(clean_input_path(ask_line("\nRun another folder? (y/N): ")))
  if (!identical(again, "y")) {
    say("\nDone.")
    break
  }
  say("")
}

if (!interactive()) quit(status = last_status)
