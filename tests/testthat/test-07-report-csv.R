test_that("CSV has one row per HTML and exact reviewer columns last", {
  run <- analyze_html_folder(FIXTURE_ROOT, scan_time = as.POSIXct("2026-07-19 16:00:00"))
  path <- tempfile(fileext = ".csv")
  write_csv_audit(run, path)
  data <- data.table::fread(path, encoding = "UTF-8")
  expect_equal(nrow(data), nrow(run$results))
  expect_equal(tail(names(data), 2L), c("Expected/Unexpected", "Comments"))
  expect_true(all(is.na(data[["Expected/Unexpected"]]) | data[["Expected/Unexpected"]] == ""))
  expect_true(all(is.na(data$Comments) | data$Comments == ""))
})

test_that("CSV starts with UTF-8 BOM and preserves multiline evidence", {
  run <- analyze_html_folder(FIXTURE_ROOT)
  path <- tempfile(fileext = ".csv")
  write_csv_audit(run, path)
  connection <- file(path, "rb")
  on.exit(close(connection))
  expect_equal(as.integer(readBin(connection, "raw", n = 3L)), c(239L, 187L, 191L))
  data <- data.table::fread(path, encoding = "UTF-8")
  mixed <- data[data[["HTML File"]] == "error.html"]
  expect_match(mixed[["Issue Types"]], "\n", fixed = TRUE)
  expect_match(mixed[["Issue Details"]], "Synthetic variable missing", fixed = TRUE)
})

test_that("CSV includes tool-side error fields", {
  run <- analyze_html_folder(FIXTURE_ROOT)
  index <- which(run$results$html_file == "unrecognized.html")
  run$results$status[index] <- "TOOL_PARSE_ERROR"
  run$results$tool_error_stage[index] <- "read_html"
  run$results$tool_error_class[index] <- "simpleError"
  run$results$tool_error_details[index] <- "Synthetic read failure"
  path <- tempfile(fileext = ".csv")
  write_csv_audit(run, path)
  data <- data.table::fread(path, encoding = "UTF-8")
  row <- data[data[["HTML File"]] == "unrecognized.html"]
  expect_equal(row[["Tool Error Stage"]], "read_html")
  expect_equal(row[["Tool Error Details"]], "Synthetic read failure")
})
