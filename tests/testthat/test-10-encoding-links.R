test_that("file URI handles spaces, unicode, hashes, and percent characters", {
  root <- new_test_directory("uri")
  path <- file.path(root, "Résumé #1 50%.html")
  writeLines("<html></html>", path)
  uri <- path_to_file_uri(path)
  expect_match(uri, "^file://")
  expect_match(uri, "R%C3%A9sum%C3%A9")
  expect_match(uri, "%231")
  expect_match(uri, "50%25")
})

test_that("special characters survive parsing and CSV output", {
  root <- new_test_directory("unicode")
  path <- file.path(root, "unicode.html")
  template <- paste(readLines(fixture("other_only.html"), warn = FALSE), collapse = "\n")
  template <- sub(
    "NOTE: Synthetic optional library is unavailable.",
    "NOTE: © ≥ − ° µ – é ü α β",
    template,
    fixed = TRUE
  )
  writeLines(enc2utf8(template), path, useBytes = TRUE)
  run <- analyze_html_folder(root)
  expect_match(run$results$issue_details, "© ≥ − ° µ – é ü α β", fixed = TRUE)
  csv <- tempfile(fileext = ".csv")
  write_csv_audit(run, csv)
  reread <- data.table::fread(csv, encoding = "UTF-8")
  expect_match(reread[["Issue Details"]], "© ≥ − ° µ – é ü α β", fixed = TRUE)
})

test_that("absolute source link points to the original HTML", {
  result <- analyze_fixture("clean.html")
  expect_equal(result$html_file_uri, path_to_file_uri(fixture("clean.html")))
  expect_match(result$html_file_uri, "clean\\.html$")
})
