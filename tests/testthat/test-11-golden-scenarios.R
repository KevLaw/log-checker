test_that("synthetic golden classifications remain pinned", {
  run <- analyze_html_folder(FIXTURE_ROOT)
  statuses <- setNames(run$results$status, run$results$html_file)
  expect_equal(statuses[["clean.html"]], "CLEAN")
  expect_equal(statuses[["error.html"]], "MIXED")
  expect_equal(statuses[["other_only.html"]], "OTHER")
  expect_equal(statuses[["resolved_history.html"]], "RESOLVED_HISTORY")
  expect_equal(statuses[["partial_resolution.html"]], "WARNING")
  expect_equal(statuses[["repeated_history.html"]], "WARNING")
  expect_equal(statuses[["conflict.html"]], "CONFLICT")
  expect_equal(statuses[["case_ambiguity.html"]], "CONFLICT")
  expect_equal(statuses[["unrecognized.html"]], "UNRECOGNIZED_HTML")
})

test_that("folder totals and exit code reconcile", {
  run <- analyze_html_folder(FIXTURE_ROOT)
  totals <- run_totals(run)
  expect_equal(totals$reviewed, 9L)
  expect_equal(totals$actionable, 7L)
  expect_equal(totals$clean, 1L)
  expect_equal(totals$resolved, 1L)
  expect_equal(totals$tool_problem, 3L)
  expect_equal(run_exit_code(run), 3L)
})

test_that("a per-file parser failure does not stop later HTML files", {
  source <- new_test_directory("continue")
  copy_fixture("clean.html", source, "b-clean.html")
  bad <- file.path(source, "a-parser-error.html")
  writeLines(c(
    "<html><body><div class='branch'>",
    "<table><tr><td>Summary of Issues within the log files in</td></tr></table>",
    "<table><thead><tr><th>Log File Name</th><th>Error</th><th>Warning</th><th>Other</th><th>User</th></tr></thead>",
    "<tbody><tr><td>x.log</td><td>1</td><td>0</td><td>0</td><td>0</td></tr></tbody></table></div>",
    "<div class='branch'><table><tr><td>Detailed issues list within the log files in</td></tr></table>",
    "<table><thead><tr><th>Log File Name</th><th>Line Number</th><th>MSGTYPE</th><th>Log Message</th></tr></thead>",
    "<tbody><tr><td></td><td>1</td><td>Error</td><td>ERROR: synthetic</td></tr></tbody></table></div>",
    "</body></html>"
  ), bad)
  run <- analyze_html_folder(source)
  statuses <- setNames(run$results$status, run$results$html_file)
  expect_equal(statuses[["a-parser-error.html"]], "TOOL_PARSE_ERROR")
  expect_equal(statuses[["b-clean.html"]], "CLEAN")
})
