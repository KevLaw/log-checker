#!/bin/sh
set -eu

tracked="$(git ls-files)"

if printf '%s\n' "$tracked" | grep -E '(^|/)(supplied/|docs/Log_Checker_Implementation_Plan_R\.md$)|\.(png|zip)$' >/dev/null; then
  echo "PRIVACY CHECK FAILED: a private screenshot/archive path is tracked."
  printf '%s\n' "$tracked" | grep -E '(^|/)(supplied/|docs/Log_Checker_Implementation_Plan_R\.md$)|\.(png|zip)$'
  exit 1
fi

if git grep -I -n -E '/Users/|/adhoc/|[A-Za-z]:\\\\Users\\\\' -- . \
  ':(exclude)scripts/check_public_tree.sh' >/dev/null 2>&1; then
  echo "PRIVACY CHECK FAILED: an absolute user/internal path is tracked."
  git grep -I -n -E '/Users/|/adhoc/|[A-Za-z]:\\\\Users\\\\' -- . \
    ':(exclude)scripts/check_public_tree.sh'
  exit 1
fi

echo "Privacy check passed: no screenshots, ZIPs, supplied artifacts, or absolute user/internal paths are tracked."
