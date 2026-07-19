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

say <- function(...) cat(..., "\n", sep = "")

have_tcltk <- requireNamespace("tcltk", quietly = TRUE) &&
  isTRUE(tryCatch({
    variable <- tcltk::tclVar("ok")
    identical(tcltk::tclvalue(variable), "ok")
  }, error = function(error) FALSE))

pick_folder <- function() {
  if (have_tcltk) {
    selected <- tryCatch(
      as.character(tcltk::tkchooseDirectory(
        title = "Choose the folder containing checker HTML files"
      )),
      error = function(error) ""
    )
    if (length(selected) && nzchar(selected[[1L]])) return(selected[[1L]])
    return("")
  }
  say("A graphical folder chooser is unavailable in this R installation.")
  say("Paste/type the source folder path instead:")
  if (interactive()) return(readline("Source folder: "))
  connection <- file("stdin", open = "r")
  on.exit(close(connection))
  value <- readLines(connection, n = 1L, warn = FALSE)
  if (length(value)) value[[1L]] else ""
}

arguments <- commandArgs(trailingOnly = TRUE)
source_folder <- if (length(arguments)) arguments[[1L]] else pick_folder()
source_folder <- clean_input_path(source_folder)
if (!nzchar(source_folder)) {
  say("Cancelled - no folder selected.")
  if (!interactive()) quit(status = 0L)
} else {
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
  status <- if (is.null(result)) 2L else run_exit_code(result)
  if (!interactive()) quit(status = status)
}
