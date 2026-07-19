test_that("clean checker section is recognized semantically", {
  parsed <- parse_checker_html(fixture("clean.html"))
  expect_length(parsed$sections, 1L)
  expect_equal(parsed$sections[[1L]]$type, "NO_ISSUES")
  expect_equal(
    parsed$sections[[1L]]$log_keys,
    c("alpha.log", "alpha1.log", "alpha2.log")
  )
})

test_that("clean classification is independent of HTML filename", {
  root <- new_test_directory("renamed")
  renamed <- copy_fixture("clean.html", root, "anything-at-all.HTML")
  result <- analyze_html_file(file_row_for(renamed))
  expect_equal(result$status, "CLEAN")
  expect_match(result$evidence_note, "explicitly reports no issues")
})

test_that("clean table requires the no-issues heading", {
  root <- new_test_directory("heading")
  path <- file.path(root, "one-column.html")
  writeLines(
    "<html><body><table><thead><tr><th>Log File Name</th></tr></thead><tbody><tr><td>x.log</td></tr></tbody></table></body></html>",
    path
  )
  result <- analyze_html_file(file_row_for(path))
  expect_equal(result$status, "UNRECOGNIZED_HTML")
})
