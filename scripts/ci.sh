#!/usr/bin/env bash
# Playwright suite, run by the shared pipeline (custom-checks): builds the site, installs the
# browsers the config uses, then runs `bun run test` against the local preview server of dist/.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
bun run build
bunx playwright install --with-deps
bun run test
