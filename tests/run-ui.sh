#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
  tap|appearance) ;;
  *) echo 'Usage: ./tests/run-ui.sh tap|appearance' >&2; exit 2 ;;
esac
tmp=$(mktemp -d)
echo "Test directory: $tmp"
cp ./*.swift "tests/$1/QA.swift" tests/functional/qbuild "$tmp/"
cd "$tmp"
bash qbuild
./PilotRunner --test
