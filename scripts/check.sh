#!/usr/bin/env bash
# Syntax-check all shell, Fish, and Python files in the repository.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo"

echo "Checking bash scripts..."
while IFS= read -r -d '' f; do
  bash -n "$f"
done < <(find . -maxdepth 3 -name '*.sh' -print0)

if command -v fish >/dev/null 2>&1; then
  echo "Checking fish scripts..."
  while IFS= read -r -d '' f; do
    fish -n "$f"
  done < <(find fish -name '*.fish' -print0)
fi

if command -v python3 >/dev/null 2>&1; then
  echo "Checking python scripts..."
  python3 -m py_compile logo/hellfire-fetch logo/make-frames.py
fi

echo "All syntax checks passed."
