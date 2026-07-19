# Testing and acceptance

## Automated suite

After one-time setup, run from the project folder:

```bash
Rscript R/run_tests.R
```

Expected result:

```text
RESULT: 133 passed, 0 failed, 0 warnings (11 test files)
```

The test suite covers:

- top-level, case-insensitive HTML discovery;
- exclusion of subfolders, links, logs, SAS, RTF, and unrelated extensions;
- semantic clean/Summary/Detail recognition;
- carried-forward log identity for blank and `&nbsp;` Detail cells;
- current Error, Warning, Other, User, mixed, and unknown categories;
- fully and partially resolved history;
- newest-only deduplication of repeated historical issues;
- Summary/Detail conflicts and case-only identity ambiguity;
- technical details for forced tool/parser failures;
- continuation after a per-file parser failure;
- linked, escaped, self-contained HTML output;
- UTF-8-with-BOM CSV output and multiline cells;
- exact blank reviewer columns;
- terminal and picker runners plus exit codes;
- source-tree before/after immutability;
- output collision handling;
- Unicode and special-character preservation.

## Private acceptance run

Real checker HTML must stay outside this repository.

1. Run the tool against the private folder.
2. Confirm that the terminal totals match the HTML and CSV.
3. Open each linked actionable HTML source.
4. Confirm that logs listed in the newest clean section are omitted from
   actionable findings.
5. Confirm that a historical log absent from the newest clean list is shown
   exactly once using its newest historical evidence.
6. Review every `OTHER`, `CONFLICT`, `TOOL_PARSE_ERROR`, and
   `UNRECOGNIZED_HTML` item.
7. Confirm the source folder has no new or changed files.

Report only whether totals and classifications are correct; no private paths,
names, messages, or source files need to be shared.
