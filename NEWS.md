# Release notes

## 1.0.0

- Initial terminal and folder-picker release for macOS and Windows.
- Reads every top-level checker HTML while leaving the source folder unchanged.
- Newest-first clean/history resolution with per-log partial resolution.
- Error, Warning, Other, User, mixed, conflict, unrecognized, and tool-error
  reporting.
- Linked self-contained HTML report and one-row-per-HTML CSV audit.
- Timestamped project-local output folders with collision protection.
- Tool-side parser diagnostics that do not blame source HTML.
- 133 automated assertions across 11 test files.
- GitHub Actions validation on macOS and Windows.
