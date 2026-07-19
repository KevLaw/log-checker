test_that("Summary and Detail sections are paired into one issue run", {
  parsed <- parse_checker_html(fixture("error.html"))
  expect_equal(vapply(parsed$sections, `[[`, character(1), "type"), c("SUMMARY", "DETAIL"))
  grouped <- group_run_sections(parsed$sections)
  expect_length(grouped$runs, 1L)
  expect_equal(grouped$runs[[1L]]$type, "issue")
  expect_length(grouped$conflicts, 0L)
})

test_that("detail rows inherit the prior nonblank log identity", {
  parsed <- parse_checker_html(fixture("error.html"))
  detail <- parsed$sections[[2L]]$data
  expect_equal(nrow(detail), 4L)
  expect_true(all(detail$log_key == "analysis.log"))
  expect_equal(detail$line_number, c("10", "11", "12", "13"))
})

test_that("checker categories, not message prefixes, determine type", {
  result <- analyze_fixture("error.html")
  expect_equal(result$status, "MIXED")
  expect_equal(result$error_count, 2L)
  expect_equal(result$warning_count, 1L)
  expect_equal(result$other_count, 1L)
  expect_match(result$issue_details, "analysis.log \\| Error \\| NOTE:")
})

test_that("a detail row without an inheritable log becomes a tool error", {
  root <- new_test_directory("carry")
  path <- file.path(root, "bad-carry.html")
  writeLines(c(
    "<html><body><div class='branch'>",
    "<table><tr><td>Summary of Issues within the log files in</td></tr></table>",
    "<table><thead><tr><th>Log File Name</th><th>Error</th><th>Warning</th><th>Other</th><th>User</th></tr></thead>",
    "<tbody><tr><td>x.log</td><td>1</td><td>0</td><td>0</td><td>0</td></tr></tbody></table></div>",
    "<div class='branch'><table><tr><td>Detailed issues list within the log files in</td></tr></table>",
    "<table><thead><tr><th>Log File Name</th><th>Line Number</th><th>MSGTYPE</th><th>Log Message</th></tr></thead>",
    "<tbody><tr><td>&nbsp;</td><td>1</td><td>Error</td><td>ERROR: synthetic</td></tr></tbody></table></div>",
    "</body></html>"
  ), path)
  result <- analyze_html_file(file_row_for(path))
  expect_equal(result$status, "TOOL_PARSE_ERROR")
  expect_equal(result$tool_error_stage, "extract_detail_table")
  expect_match(result$tool_error_details, "no log identity")
})

write_single_type_fixture <- function(type, counts) {
  root <- new_test_directory(paste0("type_", tolower(type)))
  path <- file.path(root, "type.html")
  writeLines(c(
    "<html><body><div class='branch'>",
    "<table><tr><td>Summary of Issues within the log files in</td></tr></table>",
    "<table><thead><tr><th>Log File Name</th><th>Error</th><th>Warning</th><th>Other</th><th>User</th></tr></thead>",
    sprintf(
      "<tbody><tr><td>typed.log</td><td>%d</td><td>%d</td><td>%d</td><td>%d</td></tr></tbody></table></div>",
      counts[[1L]], counts[[2L]], counts[[3L]], counts[[4L]]
    ),
    "<div class='branch'><table><tr><td>Detailed issues list within the log files in</td></tr></table>",
    "<table><thead><tr><th>Log File Name</th><th>Line Number</th><th>MSGTYPE</th><th>Log Message</th></tr></thead>",
    sprintf(
      "<tbody><tr><td>typed.log</td><td>1</td><td>%s</td><td>Synthetic typed message.</td></tr></tbody></table></div>",
      type
    ),
    "</body></html>"
  ), path)
  path
}

test_that("pure Error and User categories produce their own statuses", {
  error_path <- write_single_type_fixture("Error", c(1L, 0L, 0L, 0L))
  user_path <- write_single_type_fixture("User", c(0L, 0L, 0L, 1L))
  error_result <- analyze_html_file(file_row_for(error_path))
  user_result <- analyze_html_file(file_row_for(user_path))
  expect_equal(error_result$status, "ERROR")
  expect_equal(error_result$error_count, 1L)
  expect_equal(user_result$status, "USER")
  expect_equal(user_result$user_count, 1L)
})

test_that("new checker type is preserved and actionable", {
  path <- write_single_type_fixture("SpecialType", c(0L, 0L, 0L, 0L))
  result <- analyze_html_file(file_row_for(path))
  expect_equal(result$status, "UNRECOGNIZED_TYPE")
  expect_equal(result$issue_types, "SpecialType")
  expect_match(result$issue_details, "SpecialType", fixed = TRUE)
})
