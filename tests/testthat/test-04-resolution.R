test_that("fully covered history is resolved", {
  result <- analyze_fixture("resolved_history.html")
  expect_equal(result$status, "RESOLVED_HISTORY")
  expect_equal(result$unresolved_log_count, 0L)
  expect_equal(result$error_count, 0L)
})

test_that("partial history lists only the unresolved log", {
  result <- analyze_fixture("partial_resolution.html")
  expect_equal(result$status, "WARNING")
  expect_equal(result$unresolved_logs, "still_open.log")
  expect_false(grepl("cleared.log", result$issue_details, fixed = TRUE))
  expect_match(result$evidence_note, "Not listed as clean")
})

test_that("new clean logs absent from history are ignored", {
  result <- analyze_fixture("partial_resolution.html")
  expect_false(grepl("newly_added", result$evidence_note, fixed = TRUE))
  expect_false(grepl("newly_added", result$unresolved_logs, fixed = TRUE))
})

test_that("only newest historical occurrence contributes counts", {
  result <- analyze_fixture("repeated_history.html")
  expect_equal(result$status, "WARNING")
  expect_equal(result$error_count, 0L)
  expect_equal(result$warning_count, 1L)
  expect_match(result$issue_details, "Newer historical occurrence")
  expect_false(grepl("Older occurrence", result$issue_details, fixed = TRUE))
})

test_that("Other-only current result remains actionable and preserves message", {
  result <- analyze_fixture("other_only.html")
  expect_equal(result$status, "OTHER")
  expect_equal(result$error_count, 0L)
  expect_equal(result$other_count, 1L)
  expect_match(result$issue_details, "optional library")
})
