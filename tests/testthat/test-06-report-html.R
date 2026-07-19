test_that("HTML report contains actionable links, details, totals, and appendix", {
  run <- analyze_html_folder(FIXTURE_ROOT, scan_time = as.POSIXct("2026-07-19 16:00:00"))
  path <- tempfile(fileext = ".html")
  write_html_report(run, path)
  text <- paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  expect_match(text, "SAS Log Checker Review", fixed = TRUE)
  expect_match(text, "<meta charset=\"utf-8\"/>", fixed = TRUE)
  expect_match(text, "status-error", fixed = TRUE)
  expect_match(text, "file://", fixed = TRUE)
  expect_match(text, "optional library", fixed = TRUE)
  expect_match(text, "Complete review appendix", fixed = TRUE)
  expect_match(text, "selected source folder was read only", ignore.case = TRUE)
  expect_false(grepl("cdn\\.|https://", text, ignore.case = TRUE))
})

test_that("HTML report safely escapes source-controlled messages", {
  run <- analyze_html_folder(FIXTURE_ROOT)
  index <- which(run$results$html_file == "other_only.html")
  run$results$issue_details[index] <- "<script>alert('unsafe')</script>"
  path <- tempfile(fileext = ".html")
  write_html_report(run, path)
  text <- paste(readLines(path, warn = FALSE), collapse = "\n")
  expect_false(grepl("<script>alert", text, fixed = TRUE))
  expect_match(text, "&lt;script&gt;", fixed = TRUE)
})

test_that("tool errors appear with technical diagnostics in HTML", {
  run <- analyze_html_folder(FIXTURE_ROOT)
  index <- which(run$results$html_file == "unrecognized.html")
  run$results$status[index] <- "TOOL_PARSE_ERROR"
  run$results$tool_error_stage[index] <- "extract_detail_table"
  run$results$tool_error_class[index] <- "simpleError"
  run$results$tool_error_details[index] <- "Synthetic parser diagnostic"
  path <- tempfile(fileext = ".html")
  write_html_report(run, path)
  text <- paste(readLines(path, warn = FALSE), collapse = "\n")
  expect_match(text, "extract_detail_table", fixed = TRUE)
  expect_match(text, "Synthetic parser diagnostic", fixed = TRUE)
})
