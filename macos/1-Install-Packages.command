#!/bin/bash
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
. "$HERE/_find_rscript.sh"
RSCRIPT="$(find_rscript || true)"

if [ -z "$RSCRIPT" ]; then
  echo "R was not found."
  echo "Install R from https://cran.r-project.org/bin/macosx/ and run this again."
  read -n 1 -s -r -p "Press any key to close..."; echo
  exit 2
fi

"$RSCRIPT" "$ROOT/R/install_packages.R"
STATUS=$?
echo
read -n 1 -s -r -p "Press any key to close..."; echo
exit $STATUS
