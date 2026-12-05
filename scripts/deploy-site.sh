#!/usr/bin/env bash
# Publishes the built site to S3 and CloudFront (scripts/deploy-aws.js, with the environment's
# S3_BUCKET and CLOUDFRONT_DISTRIBUTION_ID) and reports the URL. Run by the shared pipeline.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
node scripts/deploy-aws.js
if [[ ${STAGE:?} == preview ]]; then url=${PREPROD_URL:-https://preview.santaclaus.events}; else url=${PRODUCTION_URL:-https://santaclaus.events}; fi
echo "$url" >"${DEPLOY_URL_FILE:?}"
