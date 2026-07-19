#!/bin/bash

find_rscript() {
  local candidate
  for candidate in \
    "$(command -v Rscript 2>/dev/null)" \
    "$HOME/.local/share/micromamba/envs/rtf-comparison/bin/Rscript" \
    /opt/homebrew/bin/Rscript \
    /usr/local/bin/Rscript \
    /Library/Frameworks/R.framework/Resources/bin/Rscript; do
    if [ -n "$candidate" ] && [ -x "$candidate" ]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done
  return 1
}
