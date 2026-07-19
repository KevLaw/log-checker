find_root <- function(start = getwd()) {
  current <- normalizePath(start, mustWork = FALSE)
  for (i in seq_len(12L)) {
    if (file.exists(file.path(current, "R", "log_checker.R"))) return(current)
    parent <- dirname(current)
    if (identical(parent, current)) break
    current <- parent
  }
  stop("Cannot locate repository root.")
}

LOG_ROOT <- find_root()
FIXTURE_ROOT <- file.path(LOG_ROOT, "tests", "fixtures", "synthetic")
if (!exists("LOG_CHECKER_VERSION")) source(file.path(LOG_ROOT, "R", "log_checker.R"))

fixture <- function(name) file.path(FIXTURE_ROOT, name)

file_row_for <- function(path) {
  info <- file.info(path)
  data.table::data.table(
    source_root = dirname(normalizePath(path)),
    path = normalizePath(path),
    relative_path = basename(path),
    basename = basename(path),
    size_bytes = as.numeric(info$size),
    modified_time = as.POSIXct(info$mtime)
  )
}

analyze_fixture <- function(name, scan_time = as.POSIXct("2026-07-19 16:00:00")) {
  analyze_html_file(file_row_for(fixture(name)), scan_time = scan_time)
}

new_test_directory <- function(prefix) {
  path <- tempfile(pattern = paste0(prefix, "_"))
  dir.create(path, recursive = TRUE)
  path
}

copy_fixture <- function(name, destination, new_name = name) {
  dir.create(destination, recursive = TRUE, showWarnings = FALSE)
  file.copy(fixture(name), file.path(destination, new_name), overwrite = TRUE)
  file.path(destination, new_name)
}

source_manifest <- function(path) {
  files <- sort(list.files(path, recursive = TRUE, full.names = TRUE, all.files = TRUE, no.. = TRUE))
  info <- file.info(files)
  data.frame(
    path = substring(files, nchar(normalizePath(path)) + 2L),
    size = info$size,
    modified = as.numeric(info$mtime),
    md5 = unname(tools::md5sum(files)),
    stringsAsFactors = FALSE
  )
}
