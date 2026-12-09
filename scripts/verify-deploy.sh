#!/usr/bin/env bash
# Checks a deployment once it's live (post-deploy, with DEPLOY_URL set):
#   every stage   the site answers, then the smoke, accessibility and header tests pass against it
#   production    also HTTP Observatory grade A and an OWASP ZAP baseline scan
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
: "${DEPLOY_URL:?}" "${STAGE:?}"
export BASE_URL=$DEPLOY_URL

for i in $(seq 1 30); do
  code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE_URL/")
  [[ $code == 200 ]] && break
  echo "attempt $i: HTTP $code"; sleep 5
done
[[ $code == 200 ]] || { echo "::error::$BASE_URL did not answer 200 in time"; exit 1; }

bunx playwright install --with-deps chromium
bunx playwright test --project=chromium --project=mobile-chrome

[[ $STAGE == production ]] || exit 0

host=${BASE_URL#https://}; host=${host%%/*}
tool=$(mktemp -d)
printf '{"private":true,"trustedDependencies":["@mdn/mdn-http-observatory","node_extra_ca_certs_mozilla_bundle"]}' >"$tool/package.json"
(cd "$tool" && bun add --exact @mdn/mdn-http-observatory@1.7.1 >/dev/null)
"$tool/node_modules/.bin/mdn-http-observatory-scan" "$host" | tee "$tool/observatory.txt"
grep -Eq '"grade": "A\+?"' "$tool/observatory.txt" || { echo "::error::HTTP Observatory grade is below A"; exit 1; }

# Fails on any alert the rules file doesn't ignore, as the old zaproxy/action-baseline step did.
zap=$(mktemp -d) && cp .github/zap-rules.tsv "$zap/" && chmod -R a+rwX "$zap"
docker run --rm -v "$zap:/zap/wrk/:rw" ghcr.io/zaproxy/zaproxy:stable \
  zap-baseline.py -t "$BASE_URL" -c zap-rules.tsv -a || { echo "::error::OWASP ZAP baseline scan found alerts"; exit 1; }
