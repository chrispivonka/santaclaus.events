# Working on santaclaus.events

By taking part you agree to the [code of conduct](CODE_OF_CONDUCT.md). Found a security problem? Report it privately as described in [SECURITY.md](SECURITY.md).

## Setup

You need Node.js 26 (with [nvm](https://github.com/nvm-sh/nvm), run `nvm use` in the repo) and [Bun](https://bun.com) 1.4 for installing packages and running scripts.

```sh
bun install        # also installs the pre-commit hook
bun run dev        # local site with instant reload
```

| Command             | What it does                                                                                   |
| ------------------- | ---------------------------------------------------------------------------------------------- |
| `bun run build`     | Production build into `dist/`                                                                  |
| `bun run preview`   | Serve `dist/` at http://localhost:4173                                                         |
| `bun run check`     | Format check + JavaScript lint (Vite+: Oxfmt and Oxlint)                                       |
| `bun run fmt`       | Format everything                                                                              |
| `bun run lint`      | JavaScript, CSS and HTML linting                                                               |
| `bun run test`      | Playwright tests on the built site (run `bun run build` first; `bunx playwright install` once) |
| `bun run test:a11y` | Only the accessibility tests                                                                   |
| `bun run images`    | Make AVIF/WebP versions of photos in `assets/img/`                                             |
| `bun run fonts`     | Rebuild the trimmed web fonts                                                                  |

The Content-Security-Policy is sent as a real header from `infra/content-security-policy.txt` (the deploy puts it on CloudFront), with hashes of the inlined script and styles. The build rewrites that file whenever the hashes change, so if `bun run build` leaves it modified, commit it; CI fails otherwise.

The pre-commit hook formats and lints the files you're committing. Skip it once with `git commit --no-verify`, or turn it off with `bunx vp hooks disable`.

## Branches

- **`main`** is the only long-lived branch, and it is production (https://santaclaus.events). Open pull requests against it; they're squash-merged. Their titles are [Conventional Commits](https://www.conventionalcommits.org), because the title decides whether merging releases (see [Releasing](#releasing)).
- There is no preview or preprod environment. Pull requests are checked by CI and deploy nothing.
- Every pull request has to pass the **CI passed** check, which builds the site and runs the full test suite against it. The maintainer's own pull requests merge themselves once it's green; anyone else's also needs an approving review.

## What CI checks on every pull request

| Job               | Checks                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| ----------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Format and lint   | Oxfmt formatting, Oxlint (JS), Stylelint (CSS), html-validate with its accessibility preset                                                                                                                                                                                                                                                                                                                                                         |
| Workflow security | actionlint and zizmor on `.github/workflows`; every action must be pinned to a full commit SHA                                                                                                                                                                                                                                                                                                                                                      |
| Infrastructure    | cfn-lint and Checkov on the CloudFormation in `infra/`; deliberate exceptions are explained in the template's `Metadata`                                                                                                                                                                                                                                                                                                                            |
| Build             | Vite+ build, then `scripts/check.js` (every referenced file exists, CSS inlined, the CSP in the page and the one in `infra/content-security-policy.txt` carry the same hashes)                                                                                                                                                                                                                                                                      |
| Tests             | Playwright on Chromium, Firefox and WebKit, desktop and phone. Every feature flow (advent calendar at several dates, countdown, games, letter form and its failure modes), keyboard-only use, layout at 320px, 200% text size and WCAG text spacing, focus never hidden under the sticky header, SEO metadata, security (strict CSP with Trusted Types and no violations while using everything, no outside requests, honeypot, local storage keys) |
| Accessibility     | axe-core against WCAG 2.2 AA plus best practices in both themes, on every interactive state (menu, dialog, toasts, results, form errors), reduced motion and forced colors; landmarks, live regions, 24px targets                                                                                                                                                                                                                                   |
| Lighthouse        | 3 runs; performance ≥ 90, best practices ≥ 95, accessibility and SEO 100, no console errors, byte budgets per file type                                                                                                                                                                                                                                                                                                                             |
| Links             | linkinator on internal and outside links                                                                                                                                                                                                                                                                                                                                                                                                            |
| Dependency review | Blocks new dependencies with known vulnerabilities or a strong copyleft license (GPL, AGPL, SSPL)                                                                                                                                                                                                                                                                                                                                                   |
| Security          | `scripts/check-lockfile.js` (every package in `bun.lock` from the npm registry with a sha512 integrity hash and its real name), OSV-Scanner on the lockfile (reviewed exceptions in `.github/osv-scanner.toml`), `bun audit` as a warning, gitleaks for committed secrets                                                                                                                                                                           |
| CodeQL            | Security analysis of the JavaScript and the workflows                                                                                                                                                                                                                                                                                                                                                                                               |

Every job starts with StepSecurity Harden-Runner, which records each job's network calls and process activity (visible from the run's summary) so a compromised tool phoning home stands out. Production deploys also publish a signed build provenance attestation for every file in `dist/` (public repositories only), and the branch rules only accept signed commits, which merges through GitHub always are.

Separately: OpenSSF Scorecard and CodeQL run weekly, a weekly link check of the live site opens an issue if something breaks, and Dependabot proposes grouped package and GitHub Actions updates every Monday (after a 3-day cooldown on new releases), moving each pinned action SHA and its version comment together.

## Dependency updates

Dependabot opens pull requests against `main` every week, a week after each release (the cooldown in `.github/dependabot.yml`): one grouped pull request for package minor and patch releases, one per major release, and one for GitHub Actions. The **Merge when green** workflow merges each of them, majors included, as soon as CI passes; a failing check is what holds one back. Runtime package updates are titled `fix(deps)`, so merging one releases and deploys; dev-only and Actions updates (`chore`, `ci`) ship with the next release.

## Releasing

Deploys come from GitHub Actions only: `.github/workflows/pipeline.yml`, which calls the shared pipeline in [chrispivonka/github-actions](https://github.com/chrispivonka/github-actions). Nothing reaches production except through it:

1. A pull request merges to `main`, and CI runs again there.
2. If anything merged since the last release is a `feat`, `fix`, `perf`, `refactor` or `revert` (or breaking), the pipeline tags a SemVer release (`vX.Y.Z`) with notes from the pull request titles. `docs`, `chore`, `ci`, `test`, `style` and `build` changes don't release on their own. The old date tags (`v2026.12.03` and earlier) stay as history; the first release from this pipeline is `v1.0.0`.
3. The release deploys to the `production` environment. `scripts/deploy-site.sh` builds the site and publishes `dist/` to the production S3 bucket with `scripts/deploy-aws.js` (files first, then the pages, then a CloudFront invalidation), and `scripts/verify-deploy.sh` then runs the smoke, accessibility and header tests against https://santaclaus.events, followed by the MDN HTTP Observatory and an OWASP ZAP baseline scan. `scripts/deploy-apps-script.sh` pushes the forms' Google Apps Scripts when `apps-script/` changed since the live release (setup in `apps-script/README.md`).

**Deploying by hand or rolling back:** Actions → **Pipeline** → **Run workflow** → enter a release tag, and it deploys that tag to production. Every file the bucket held in the last 30 days is also still there as an older S3 object version.

## One-time repository settings

These live in GitHub and AWS settings, not in the code. The branch and tag rulesets, the automation app and the `production` environment are set up the same way for every repository by `bootstrap/setup.sh` in chrispivonka/github-actions.

1. **Security:** Settings → Advanced Security → turn on **Dependency graph**, **Private vulnerability reporting**, **Dependabot alerts**, **Dependabot security updates**, **Secret scanning** and **Push protection**.
2. **Pull requests:** Settings → General → keep **Automatically delete head branches** on.
3. **AWS hosting:** see [AWS setup](#aws-setup) below.
4. **Production environment (optional):** Settings → Environments → `production` → tick **Required reviewers** and add yourself if you want a manual approval before each production deploy; otherwise releases deploy on their own once CI is green on `main`.

## AWS setup

Everything lives in **us-east-1** (CloudFront only takes certificates from there). DNS for santaclaus.events is a Route 53 hosted zone, because the bare domain has to point at CloudFront with an alias record, which most registrars' DNS cannot do. Production is one CloudFormation stack from `infra/site.yml`: a private, versioned S3 bucket, a CloudFront distribution with HTTP/3 and the security headers, its ACM certificate (validated automatically through Route 53), and an IAM role that only jobs in the `production` GitHub environment can assume, and only to publish to that bucket.

1. **Route 53 serves the domain's DNS.** Use the existing hosted zone for santaclaus.events, or create one. If the registrar's nameservers point elsewhere, first copy the current records into the zone, then set the registrar's nameservers to the zone's four NS values, so nothing changes for visitors.
2. **GitHub's OIDC provider, once per AWS account:** `aws iam create-open-id-connect-provider --url https://token.actions.githubusercontent.com --client-id-list sts.amazonaws.com` (an "already exists" error is fine).
3. **The stack** (the hosted zone ID is in Route 53 → Hosted zones):

   ```sh
   aws cloudformation deploy --region us-east-1 --capabilities CAPABILITY_IAM \
     --template-file infra/site.yml --stack-name santaclaus-production \
     --parameter-overrides EnvironmentName=production DomainName=santaclaus.events HostedZoneId=<zone id> WwwRedirect=true AttachDomain=false

   aws cloudformation describe-stacks --region us-east-1 --stack-name santaclaus-production --query 'Stacks[0].Outputs'
   ```

   `AttachDomain=false` leaves the domain names off the new distribution, because CloudFront refuses a name another distribution still holds (an older site's, here). Step 6 moves them over. Without an older distribution, leave it out.

4. **GitHub environment variables:** Settings → Environments → `production` → **Environment variables** → add `AWS_ROLE_ARN`, `S3_BUCKET` and `CLOUDFRONT_DISTRIBUTION_ID` from the stack's outputs. No secrets are needed for the site. The repository variable `PRODUCTION_URL` says where the post-deploy checks look; until the DNS switch below, set `PRODUCTION_URL` to `https://` plus the production stack's `CloudFrontDomainName`.
5. **First deploy:** Actions → **Pipeline** → **Run workflow** with the latest release tag. Check it on its CloudFront domain name.
6. **Switch DNS** in the Route 53 zone: edit the bare domain and `www` into **Alias** A records (and add matching alias AAAA records) pointing at the production stack's CloudFront distribution. Editing a record in place switches it with no gap. Then remove the `PRODUCTION_URL` variable (or set it to `https://santaclaus.events`).

   If production was created with `AttachDomain=false`, move the names over first, with no downtime: add TXT records `_santaclaus.events` and `_www.santaclaus.events` whose value is the production `CloudFrontDomainName`, then run `aws cloudfront associate-alias --target-distribution-id <production distribution id> --alias santaclaus.events` (and again with `--alias www.santaclaus.events`). That takes each name off the old distribution and onto the new one in one step. Switch the DNS records as above, then re-run the production stack deploy with `AttachDomain=true` (a re-run keeps earlier parameter values unless told otherwise) so the stack records the names. The TXT records can go afterwards.

**After updating the stack,** run the Pipeline workflow by hand with the live release tag: the stack resets the Content-Security-Policy header to a placeholder whenever it updates that policy, and the deploy puts the real one back.
