#!/usr/bin/env bash
# Pushes the letter and booking Apps Script projects and points their deployments at this
# release, skipping a project whose files haven't changed since the release that's live. Run by
# the shared pipeline in production, with CLASPRC_LETTER/CLASPRC_BOOKING and the
# LETTER_*/BOOKING_* script and deployment IDs from the production environment.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
git fetch -q --unshallow --tags --filter=blob:none origin 2>/dev/null || git fetch -q --tags --filter=blob:none origin
tag=$(git describe --tags --exact-match HEAD 2>/dev/null || git rev-parse --short HEAD)
umask 077

for project in letter booking; do
  upper=${project^^}
  creds_var="CLASPRC_$upper" script_var="${upper}_SCRIPT_ID" deployment_var="${upper}_DEPLOYMENT_ID"
  creds=${!creds_var:-} script_id=${!script_var:-} deployment_id=${!deployment_var:-}
  if [[ -z $creds || -z $script_id || -z $deployment_id ]]; then
    echo "::notice::Skipping $project.gs: add $creds_var, $script_var and $deployment_var to the production environment (see apps-script/README.md)."
    continue
  fi
  auth="$RUNNER_TEMP/clasprc-$project.json" dir="$RUNNER_TEMP/$project"
  printf '%s' "$creds" >"$auth"
  files=(apps-script/common.gs "apps-script/$project.gs" apps-script/appsscript.json)
  mkdir -p "$dir" && cp "${files[@]}" "$dir/"
  printf '{"scriptId":"%s","rootDir":"."}' "$script_id" >"$dir/.clasp.json"
  clasp() { (cd "$dir" && bunx @google/clasp@3.4.1 --auth "$auth" "$@"); }
  # The live deployment's description is the tag it was deployed from (SemVer, or older CalVer).
  live=$(clasp list-deployments | grep -F "$deployment_id" | grep -oE 'v[0-9]+(\.[0-9]+)+' | head -n 1 || true)
  if [[ -n $live ]] && git rev-parse -q --verify "refs/tags/$live" >/dev/null && git diff --quiet "$live" HEAD -- "${files[@]}"; then
    echo "::notice::$project.gs is unchanged since $live, which is live; nothing to deploy."
  else
    echo "Live: ${live:-unknown}. Deploying $project.gs from $tag."
    clasp push --force
    clasp update-deployment "$deployment_id" --description "$tag"
  fi
  rm -f "$auth"
done
