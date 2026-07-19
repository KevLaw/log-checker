# Repository guide

Read this before making changes.

## Non-negotiable behavior

- Inspect top-level `.html` files only.
- Never open, parse, validate, rename, or write `.log` files.
- Never write anything inside the selected source folder.
- Write exactly one HTML and one CSV into a timestamped folder under the
  project-local `outputs/`.
- Treat checker history as newest-first.
- Only the first/top clean list resolves older issues.
- If history is partially resolved, report only the logs absent from the newest
  clean list.
- For repeated unresolved history, use only the newest occurrence per log.
- Carry forward the last nonblank log identity through Detail rows whose first
  cell is empty or `&nbsp;`.
- All non-clean types are actionable.
- Parser failures must include stage/class/message details and must not blame
  the source HTML.
- Continue after a per-file failure.
- Keep `Expected/Unexpected` and `Comments` blank and last in CSV output.

## Privacy

Never commit:

- screenshots or ZIP archives;
- `supplied/`;
- real checker HTML or `.log` files;
- runtime `outputs/`;
- internal paths, study identifiers, usernames, or real messages;
- the local private planning document.

Run `scripts/check_public_tree.sh` before every commit.

## Commands

```bash
Rscript R/install_packages.R
Rscript R/run_tests.R
Rscript R/run_log_checker_paths.R "/path/to/source"
```

All tests must pass before publishing:

```text
133 passed, 0 failed, 0 warnings
```

## Architecture

- `R/log_checker.R`: discovery, semantic HTML parsing, run grouping, resolution,
  reporting, exit codes, and output archival.
- `R/run_log_checker_paths.R`: terminal paste-path runner.
- `R/run_log_checker_picker.R`: folder-picker runner.
- `tests/testthat/`: 11 focused suites.
- `tests/fixtures/synthetic/`: public synthetic HTML only.
- `macos/` and `windows/`: double-click launchers.

Keep parser, resolver, and reporters independently testable. Do not use colors,
CSS classes, screenshots, or message-prefix heuristics as the classification
source; use semantic headings, table headers, and checker-provided categories.
