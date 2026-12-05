#!/usr/bin/env bash
# Playwright suite, run by the shared pipeline (custom-checks): installs the browsers the config
# uses, then runs `bun run test` against the local preview server.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
bunx playwright install --with-deps
bun run test
