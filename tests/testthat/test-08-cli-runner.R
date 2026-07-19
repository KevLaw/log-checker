copy_runner_tool <- function() {
  root <- new_test_directory("runner_tool")
  dir.create(file.path(root, "R"), recursive = TRUE)
  file.copy(
    file.path(LOG_ROOT, "R", c(
      "log_checker.R", "run_log_checker_paths.R", "run_log_checker_picker.R"
    )),
    file.path(root, "R")
  )
  root
}

run_script <- function(script, arguments) {
  output <- suppressWarnings(system2(
    file.path(R.home("bin"), "Rscript"),
    c(script, arguments),
    stdout = TRUE,
    stderr = TRUE
  ))
  status <- attr(output, "status")
  if (is.null(status)) status <- 0L
  list(status = as.integer(status), output = output)
}

test_that("path runner returns 0 and creates both outputs for clean input", {
  tool <- copy_runner_tool()
  source <- new_test_directory("runner_clean")
  copy_fixture("clean.html", source)
  result <- run_script(file.path(tool, "R", "run_log_checker_paths.R"), source)
  expect_equal(result$status, 0L)
  expect_true(any(grepl("HTML report:", result$output, fixed = TRUE)))
  expect_length(list.files(file.path(tool, "outputs"), pattern = "\\.html$", recursive = TRUE), 1L)
  expect_length(list.files(file.path(tool, "outputs"), pattern = "\\.csv$", recursive = TRUE), 1L)
})

test_that("path runner returns 1 for ordinary actionable input", {
  tool <- copy_runner_tool()
  source <- new_test_directory("runner_issue")
  copy_fixture("other_only.html", source)
  result <- run_script(file.path(tool, "R", "run_log_checker_paths.R"), source)
  expect_equal(result$status, 1L)
  expect_true(any(grepl("[OTHER]", result$output, fixed = TRUE)))
})

test_that("path runner returns 2 for invalid source and produces no pair", {
  tool <- copy_runner_tool()
  result <- run_script(
    file.path(tool, "R", "run_log_checker_paths.R"),
    file.path(tool, "missing")
  )
  expect_equal(result$status, 2L)
  expect_false(dir.exists(file.path(tool, "outputs")))
})

test_that("picker runner supports preset path for automation", {
  tool <- copy_runner_tool()
  source <- new_test_directory("picker_clean")
  copy_fixture("clean.html", source)
  result <- run_script(file.path(tool, "R", "run_log_checker_picker.R"), source)
  expect_equal(result$status, 0L)
  expect_length(list.files(file.path(tool, "outputs"), pattern = "\\.csv$", recursive = TRUE), 1L)
})
