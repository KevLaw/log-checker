test_that("discovery finds only top-level HTML files case-insensitively", {
  root <- new_test_directory("discover")
  copy_fixture("clean.html", root, "a.html")
  copy_fixture("clean.html", root, "B.HTML")
  writeLines("not inspected", file.path(root, "ignored.log"))
  writeLines("not inspected", file.path(root, "ignored.txt"))
  nested <- file.path(root, "nested")
  dir.create(nested)
  copy_fixture("error.html", nested, "nested.html")

  found <- discover_html_files(root)
  expect_equal(sort(found$basename), c("a.html", "B.HTML"))
  expect_false(any(grepl("nested", found$path, fixed = TRUE)))
  expect_false(any(grepl("\\.log$", found$path)))
})

test_that("discovery ignores symbolic links when supported", {
  root <- new_test_directory("symlink")
  target <- copy_fixture("clean.html", root, "real.html")
  link <- file.path(root, "linked.html")
  created <- suppressWarnings(file.symlink(target, link))
  skip_if_not(created)
  found <- discover_html_files(root)
  expect_equal(found$basename, "real.html")
})

test_that("discovery rejects missing and empty folders", {
  expect_error(discover_html_files(file.path(tempdir(), "definitely_missing")), "not found")
  empty <- new_test_directory("empty")
  expect_error(discover_html_files(empty), "No top-level .html")
})

test_that("input path cleanup accepts surrounding quotes", {
  expect_equal(clean_input_path('  "/tmp/a b"  '), "/tmp/a b")
  expect_equal(clean_input_path("'/tmp/c'"), "/tmp/c")
})
