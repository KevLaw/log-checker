test_that("Summary and Detail count mismatch is a conflict", {
  result <- analyze_fixture("conflict.html")
  expect_equal(result$status, "CONFLICT")
  expect_match(result$evidence_note, "Summary=2, Detail=1")
})

test_that("case-only clean/history mismatch is documented, not silently merged", {
  result <- analyze_fixture("case_ambiguity.html")
  expect_equal(result$status, "CONFLICT")
  expect_equal(result$unresolved_logs, "casename.log")
  expect_match(result$evidence_note, "Case-only")
})

test_that("unmatched sections are conflicts", {
  parsed <- parse_checker_html(fixture("error.html"))
  grouped <- group_run_sections(parsed$sections[1L])
  expect_length(grouped$conflicts, 1L)
  expect_match(grouped$conflicts, "Unmatched SUMMARY")
})

test_that("forced parser errors retain stage, class, and details", {
  old_options <- options(log_checker.force_error_stage = "find_tables")
  on.exit(options(old_options), add = TRUE)
  result <- analyze_fixture("clean.html")
  expect_equal(result$status, "TOOL_PARSE_ERROR")
  expect_equal(result$tool_error_stage, "find_tables")
  expect_equal(result$tool_error_class, "simpleError")
  expect_match(result$tool_error_details, "Forced test failure")
  expect_match(result$evidence_note, "parser/tool limitation")
})

test_that("unrecognized valid HTML is not blamed as malformed", {
  result <- analyze_fixture("unrecognized.html")
  expect_equal(result$status, "UNRECOGNIZED_HTML")
  expect_match(result$evidence_note, "tool read this HTML")
  expect_false(grepl("malformed", result$evidence_note, ignore.case = TRUE))
})
