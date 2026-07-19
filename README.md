# SAS Log Checker Review Tool

An R utility that reviews every top-level SAS log-checker HTML report in a
selected folder, separates current findings from resolved history, and creates:

- a linked HTML report for fast manual review; and
- a CSV audit worksheet with one row per HTML file plus blank
  `Expected/Unexpected` and `Comments` columns.

The selected source folder is read only. The tool never opens `.log` files and
ignores every non-HTML file.

## Download and keep the folder intact

Download the repository ZIP from GitHub, extract it, and keep the complete
folder together. The scripts locate `R/` and `outputs/` relative to their own
location, so the whole folder can live on the Desktop, a network location, or a
USB drive.

Start with:

- [START HERE (Mac).txt](START%20HERE%20%28Mac%29.txt)
- [START HERE (Windows).txt](START%20HERE%20%28Windows%29.txt)

## Quick start

Install [R 4.x](https://cran.r-project.org/) once, then use the launcher folder
for your computer.

| Task | macOS | Windows |
|---|---|---|
| Install required R packages | `macos/1-Install-Packages.command` | `windows\1-Install-Packages.bat` |
| Run by pasting a folder path | `macos/2-Run-Log-Checker.command` | `windows\2-Run-Log-Checker.bat` |
| Run with a folder chooser | `macos/2b-Run-With-Folder-Picker.command` | `windows\2b-Run-With-Folder-Picker.bat` |
| Run all automated tests | `macos/3-Run-Tests.command` | `windows\3-Run-Tests.bat` |

The first setup installs five CRAN packages:
`xml2`, `rvest`, `data.table`, `testthat`, and `htmltools`.

## What a run does

The tool:

1. reads every top-level `.html` file, regardless of filename prefix;
2. recognizes clean, Summary, and Detail tables by their headings and headers;
3. treats document history as newest-first;
4. allows only the newest top “no issues” list to clear older findings;
5. reports only logs not cleared by that newest list;
6. keeps the newest historical occurrence when the same unresolved log appears
   repeatedly;
7. reports Error, Warning, Other, User, mixed, conflicting, unrecognized, and
   parser/tool-error conditions;
8. writes both outputs under the tool folder.

Every completed run creates:

```text
outputs/YYYYMMDD_HHMMSS/
├── log_check_YYYYMMDD_HHMMSS.html
└── log_check_YYYYMMDD_HHMMSS.csv
```

The HTML filename is a link to the original checker HTML. The CSV keeps all
affected logs, issue types, and messages line-separated inside that HTML file's
single row. Previous runs are never deleted or overwritten.

## Result statuses

| Status | Meaning |
|---|---|
| `CLEAN` | Newest run explicitly reports no issues. |
| `RESOLVED_HISTORY` | Every historical non-clean log appears in the newest clean list. |
| `ERROR`, `WARNING`, `OTHER`, `USER` | One unresolved checker category. |
| `MIXED` | More than one unresolved checker category. |
| `UNRECOGNIZED_TYPE` | The checker supplied a new nonblank category. |
| `CONFLICT` | Summary/Detail evidence is inconsistent or log identity is ambiguous. |
| `TOOL_PARSE_ERROR` | A named tool stage failed; technical details are included. |
| `UNRECOGNIZED_HTML` | The file was readable but did not match the checker structure. |

The checker HTML is the gold standard. Parser failures are described as tool
limitations and never presented as proof that the source file is malformed.

## Command-line use

From the project folder:

```bash
Rscript R/install_packages.R
Rscript R/run_tests.R
Rscript R/run_log_checker_paths.R "/path/to/checker-folder"
Rscript R/run_log_checker_picker.R
```

Exit codes:

| Code | Meaning |
|---|---|
| `0` | Complete scan with no actionable or tool-problem files. |
| `1` | One or more ordinary actionable findings. |
| `2` | Invalid input or fatal failure; no complete output pair. |
| `3` | Tool parse error, unrecognized HTML, or conflict; output pair still created. |

## Validation

Run:

```bash
Rscript R/run_tests.R
```

Expected:

```text
RESULT: 133 passed, 0 failed, 0 warnings (11 test files)
```

The suite covers discovery, semantic parsing, history resolution, carried-forward
log identities, conflicts, diagnostics, reports, CSV encoding, links, launchers,
source-folder immutability, and pinned synthetic golden scenarios.

See [docs/TESTING.md](docs/TESTING.md) for validation details.

## Privacy

Do not add real checker HTML, logs, screenshots, generated outputs, internal
paths, or study information to this repository. The committed fixtures are
synthetic. A repository check and CI guard reject screenshot/archive files and
absolute user/internal paths.

## License

No license is granted at this time.
