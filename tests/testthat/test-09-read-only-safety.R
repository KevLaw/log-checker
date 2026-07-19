test_that("complete scan leaves source tree byte-for-byte and timestamp unchanged", {
  source <- new_test_directory("readonly_source")
  copy_fixture("clean.html", source)
  copy_fixture("other_only.html", source)
  writeLines("must never be read or changed", file.path(source, "ignored.log"))
  before <- source_manifest(source)
  tool <- new_test_directory("readonly_tool")
  run <- execute_log_check(source, root = tool, progress = FALSE, console = FALSE)
  after <- source_manifest(source)
  expect_equal(after, before)
  expect_true(startsWith(run$output_directory, normalizePath(tool)))
  expect_false(startsWith(run$output_directory, normalizePath(source)))
})

test_that("same-second runs create collision-safe sibling folders", {
  source <- new_test_directory("collision_source")
  copy_fixture("clean.html", source)
  tool <- new_test_directory("collision_tool")
  timestamp <- as.POSIXct("2026-07-19 16:00:00")
  first <- execute_log_check(source, root = tool, progress = FALSE, console = FALSE,
                             scan_time = timestamp)
  second <- execute_log_check(source, root = tool, progress = FALSE, console = FALSE,
                              scan_time = timestamp)
  expect_false(identical(first$output_directory, second$output_directory))
  expect_match(basename(first$output_directory), "^20260719_160000$")
  expect_match(basename(second$output_directory), "^20260719_160000_001$")
})

test_that("non-HTML files are ignored even when present", {
  source <- new_test_directory("ignore_nonhtml")
  copy_fixture("clean.html", source)
  writeLines("not HTML", file.path(source, "program.log"))
  writeLines("not HTML", file.path(source, "program.rtf"))
  writeLines("not HTML", file.path(source, "program.sas"))
  run <- analyze_html_folder(source)
  expect_equal(nrow(run$results), 1L)
  expect_equal(run$results$html_file, "clean.html")
})
