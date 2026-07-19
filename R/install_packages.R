#!/usr/bin/env Rscript

packages <- c("xml2", "rvest", "data.table", "testthat", "htmltools")
repository <- "https://cloud.r-project.org"

cat("============================================================\n")
cat("SAS Log Checker Review Tool - one-time package setup\n")
cat("============================================================\n")
cat("R version: ", R.version.string, "\n\n", sep = "")

can_write <- function(directory) {
  if (!dir.exists(directory)) return(FALSE)
  probe <- file.path(directory, paste0(".log_checker_write_test_", Sys.getpid()))
  ok <- suppressWarnings(tryCatch(isTRUE(file.create(probe)), error = function(error) FALSE))
  if (ok) unlink(probe)
  ok
}

main_library <- .libPaths()[[1L]]
if (can_write(main_library)) {
  target_library <- main_library
} else {
  target_library <- Sys.getenv("R_LIBS_USER")
  if (!nzchar(target_library) || identical(target_library, "NULL")) {
    version <- paste(R.version$major, sub("\\..*$", "", R.version$minor), sep = ".")
    target_library <- if (.Platform$OS.type == "windows") {
      file.path(path.expand("~"), "R", "win-library", version)
    } else {
      file.path(path.expand("~"), "R", "library", version)
    }
  }
  dir.create(target_library, recursive = TRUE, showWarnings = FALSE)
}
if (!target_library %in% .libPaths()) .libPaths(c(target_library, .libPaths()))

cat("Installing into:\n  ", target_library, "\n\n", sep = "")
installed <- vapply(packages, requireNamespace, logical(1), quietly = TRUE)
missing <- packages[!installed]
if (length(missing)) {
  cat("Installing missing packages: ", paste(missing, collapse = ", "), "\n", sep = "")
  cat("This can take a few minutes on the first run.\n\n")
  install.packages(missing, repos = repository, lib = target_library)
} else {
  cat("All required packages are already installed.\n")
}

cat("\nFinal package status\n")
cat("--------------------\n")
ready <- vapply(packages, requireNamespace, logical(1), quietly = TRUE)
for (package in packages) {
  cat(sprintf("  %-12s %s\n", package, if (ready[[package]]) "OK" else "MISSING"))
}

if (all(ready)) {
  cat("\nSUCCESS - setup is complete.\n")
  quit(status = 0L)
}

cat("\nERROR - one or more packages did not install.\n")
cat("Check the messages above and your internet connection, then run setup again.\n")
quit(status = 1L)
