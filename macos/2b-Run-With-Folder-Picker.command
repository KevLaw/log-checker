#!/bin/bash
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
. "$HERE/_find_rscript.sh"
RSCRIPT="$(find_rscript || true)"

if [ -z "$RSCRIPT" ]; then
  echo "R was not found. Install R, then run macos/1-Install-Packages.command."
  read -n 1 -s -r -p "Press any key to close..."; echo
  exit 2
fi

"$RSCRIPT" "$ROOT/R/run_log_checker_picker.R"
STATUS=$?
echo
read -n 1 -s -r -p "Press any key to close..."; echo
exit $STATUS
