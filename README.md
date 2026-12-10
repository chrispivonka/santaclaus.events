# santaclaus.events

[![Pipeline](https://github.com/chrispivonka/santaclaus.events/actions/workflows/pipeline.yml/badge.svg?branch=main)](https://github.com/chrispivonka/santaclaus.events/actions/workflows/pipeline.yml)
[![Release](https://img.shields.io/github/v/release/chrispivonka/santaclaus.events?sort=semver)](https://github.com/chrispivonka/santaclaus.events/releases/latest)
[![Website](https://img.shields.io/website?url=https%3A%2F%2Fsantaclaus.events&label=santaclaus.events)](https://santaclaus.events)
[![Last commit](https://img.shields.io/github/last-commit/chrispivonka/santaclaus.events/main)](https://github.com/chrispivonka/santaclaus.events/commits/main)
[![Open PRs](https://img.shields.io/github/issues-pr/chrispivonka/santaclaus.events)](https://github.com/chrispivonka/santaclaus.events/pulls)

[![Vite+](https://img.shields.io/github/package-json/dependency-version/chrispivonka/santaclaus.events/dev/vite-plus?logo=vite&label=vite%2B)](https://viteplus.dev)
[![Playwright](https://img.shields.io/github/package-json/dependency-version/chrispivonka/santaclaus.events/dev/@playwright/test?logo=playwright&label=playwright)](https://playwright.dev)
[![Bun](https://img.shields.io/badge/package%20manager-bun-f9f1e1?logo=bun&logoColor=black)](https://bun.sh)
[![AWS](https://img.shields.io/badge/hosted%20on-AWS-232f3e?logo=amazonwebservices)](https://aws.amazon.com)
[![WCAG 2.2 AA](https://img.shields.io/badge/accessibility-WCAG%202.2%20AA-success)](CONTRIBUTING.md#what-ci-checks-on-every-pull-request)
[![Dependabot](https://img.shields.io/badge/dependabot-enabled-025e8c?logo=dependabot)](.github/dependabot.yml)
[![Conventional Commits](https://img.shields.io/badge/Conventional%20Commits-1.0.0-fe5196?logo=conventionalcommits&logoColor=white)](https://www.conventionalcommits.org)

The website for [Santa Claus Events](https://santaclaus.events): a single static page in plain
HTML, CSS and JavaScript with no framework. Visitors see upcoming events, write a letter to Santa,
request a booking, and play with the extras: an advent calendar, snow, the flying sleigh, the
Nice List checker and more.

| Site                                           | What it is                                        | Access                          |
| ---------------------------------------------- | ------------------------------------------------- | ------------------------------- |
| [santaclaus.events](https://santaclaus.events) | The public site (`www.` redirects here)           | Everyone                        |
| Letter and booking forms                       | Two Google Apps Script web apps the forms post to | Public endpoints, spam-filtered |

## Contents

- [Architecture](#architecture)
- [Repository layout](#repository-layout)
- [Getting started](#getting-started)
- [Scripts](#scripts)
- [Updating content](#updating-content)
- [Testing](#testing)
- [CI/CD and releases](#cicd-and-releases)
- [Infrastructure](#infrastructure)
- [Contributing](#contributing)
- [License](#license)

## Architecture

```mermaid
flowchart LR
  visitor([Visitor]) --> cf[CloudFront<br/>security headers + CSP]
  cf --> s3[(S3: built site)]
  visitor --> cal[Google Calendar embed]
  visitor -- letters and bookings --> gas[Apps Script web apps<br/>letter.gs, booking.gs]
  gas --> mail[Email to the team]
```

- **Site:** one static page. [Vite+](https://viteplus.dev) (Vite 8 with Rolldown, plus Oxlint and
  Oxfmt) builds it into `dist/`, minifying everything, fingerprinting file names so browsers can
  cache them for a year, inlining the stylesheet and generating the Content-Security-Policy.
- **Events** come from an embedded public Google Calendar.
- **Forms:** letters and booking requests post to Google Apps Script web apps (`apps-script/`),
  which validate every field, filter spam and email the team. Recipient addresses live in each
  script's properties in Google, never in this repository.
- **Infrastructure:** a private S3 bucket behind CloudFront, defined in CloudFormation and deployed
  by the shared pipeline.

## Repository layout

```
index.html           The page
404.html             The not-found page
css/styles.css       All styles (light and dark themes are color tokens at the top)
js/
  main.js            Countdown, theme toggle, mobile menu, the letter and booking forms
  fun.js             The extras: snow, confetti, lights, sleigh, advent calendar, Nice List...
  theme-init.js      Applies the saved light/dark choice before the page paints
assets/img/          Photos as AVIF and WebP (phone and desktop sizes), JPEG fallback
assets/fonts/        Self-hosted fonts, trimmed to the characters and weights used
public/              Files copied as-is: icons, social image, robots.txt, sitemap, manifest
vite.config.js       The build, including the Content-Security-Policy
apps-script/         The Google Apps Scripts the forms post to (see its README)
infra/
  site.yml           CloudFormation: S3, CloudFront, certificate, deploy role
  content-security-policy.txt   The CSP header the deploy puts on CloudFront
scripts/
  deploy-site.sh     The site deploy the pipeline runs on every release
  deploy-apps-script.sh   Pushes changed Apps Script projects and repoints their deployments
  verify-deploy.sh   Post-deploy checks against the live site
  ci.sh              Extra CI checks: build, then the Playwright suite
  check.js           Checks the built dist/ (verify:dist)
tests/               Playwright end-to-end, accessibility, security, SEO and script tests
```

## Getting started

### Prerequisites

| Tool                          | Version | Pinned in                          |
| ----------------------------- | ------- | ---------------------------------- |
| [Bun](https://bun.sh)         | 1.4     | `packageManager` in `package.json` |
| [Node.js](https://nodejs.org) | 26      | `.nvmrc` (`nvm use`) and `engines` |

### Run the site locally

```sh
bun install        # also installs the pre-commit hook
bun run dev        # local site with instant reload
```

The pre-commit hook formats and lints the files you're committing. Skip it once with
`git commit --no-verify`, or turn it off with `bunx vp hooks disable`.

`bunfig.toml` won't install a package version until it has been public for 3 days and runs no
dependency install scripts.

## Scripts

| Command               | What it does                                                                                   |
| --------------------- | ---------------------------------------------------------------------------------------------- |
| `bun run dev`         | Local site with instant reload                                                                 |
| `bun run build`       | Production build into `dist/`                                                                  |
| `bun run preview`     | Serve `dist/` at <http://localhost:4173>                                                       |
| `bun run check`       | Format check and JavaScript lint (Oxfmt and Oxlint)                                            |
| `bun run fmt`         | Format everything                                                                              |
| `bun run lint`        | JavaScript, CSS and HTML linting                                                               |
| `bun run verify:dist` | Check the built `dist/`                                                                        |
| `bun run test`        | Playwright tests on the built site (run `bun run build` first; `bunx playwright install` once) |
| `bun run test:a11y`   | Only the accessibility tests                                                                   |
| `bun run images`      | Make AVIF/WebP versions of photos in `assets/img/`                                             |
| `bun run fonts`       | Rebuild the trimmed web fonts                                                                  |

The build rewrites `infra/content-security-policy.txt` whenever the hashes of the inlined script
and styles change. If `bun run build` leaves it modified, commit it; CI fails otherwise.

## Updating content

- **Events:** add them to the embedded public Google Calendar and they appear on the site.
- **About text:** the `about-blurb` paragraph in `index.html`.
- **Advent calendar:** the `advent` list in `js/fun.js`. Doors unlock by the visitor's local date
  from December 1st and stay open until January 6th.
- **North Pole status:** lines and meters are made up from today's date in `js/fun.js`.
- **Reindeer talents, elf names and Nice List notes:** plain lists near the bottom of `js/fun.js`.
- **Who receives letters and bookings:** each Apps Script project's Script Properties in Google.

Sounds are off by default and synthesized in the browser (no audio files). Everything respects the
visitor's reduced-motion setting.

## Testing

- **Playwright** runs every spec in five projects: Chromium, Firefox, WebKit, a Pixel 7 and an
  iPhone 15. The specs cover the page and its features, keyboard use, layout, SEO, security
  headers, the Apps Script handlers, and accessibility with axe (`@a11y`).
- **Lighthouse** scores performance, accessibility, best practices and SEO, and enforces byte
  budgets (`lighthouserc.json`).
- **Links:** every pull request checks the site's links, and a weekly run (`links.yml`) checks the
  live site, tracking failures in one issue.
- **After each deploy**, `scripts/verify-deploy.sh` checks that the site answers, re-runs the smoke,
  accessibility and header tests against it, and requires an HTTP Observatory grade A and a clean
  OWASP ZAP baseline scan.

## CI/CD and releases

CI and deploys come from the shared
[`chrispivonka/github-actions`](https://github.com/chrispivonka/github-actions) pipeline
(`.github/workflows/pipeline.yml`), which detects the languages in the repo and runs the matching
checks.

| Event           | What happens                                                                                                                                     |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| Pull request    | PR title check, secret and vulnerability scans, workflow lint, lint/check/build, `verify:dist`, the Playwright suite, Lighthouse and link checks |
| Merge to `main` | CI, then a release; `feat`, `fix`, `perf`, `refactor`, `revert` or breaking changes also deploy the site and the Apps Scripts to production      |
| Manual run      | Redeploy a release tag to production (rollback)                                                                                                  |

- **There are no preview environments.** Merging to `main` is what goes live.
- PR titles must follow [Conventional Commits](https://www.conventionalcommits.org); the title
  decides whether a merge deploys.
- Dependabot opens weekly updates for bun packages and GitHub Actions. Updates, majors included,
  merge themselves once the pipeline passes (`merge-when-green.yml`). Playwright 1.65.x is skipped
  because its Firefox crashes the "every interactive state" accessibility test.

## Infrastructure

The site deploy (`scripts/deploy-site.sh`) builds the site and publishes `dist/` to the S3 bucket
with `scripts/deploy-aws.js`, caching fingerprinted files in `/static/` for a year and keeping the
Content-Security-Policy header on CloudFront in step with `infra/content-security-policy.txt`. The
other security headers are in the CloudFront response headers policy in `infra/site.yml`.

The Apps Script deploy (`scripts/deploy-apps-script.sh`) pushes the letter and booking projects
and points their deployments at the release, skipping a project whose files haven't changed.

AWS access uses OIDC, so no keys are stored. The Content-Security-Policy lives in `vite.config.js`
and only allows the outside services the page uses (the Google Calendar embed and the Apps Script
form endpoints). Add a domain there before adding another service such as analytics or an embed.

## Contributing

- [CONTRIBUTING.md](CONTRIBUTING.md): setup, branches, releasing, and every check a change must
  pass. Every change goes through a pull request that only the maintainer can merge.
- [SECURITY.md](SECURITY.md): report security problems privately, never in a public issue.
- [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md): this is a family-friendly project; please keep it that
  way.

## License

All rights reserved: see [LICENSE](LICENSE). The code, photos, written content and the Santa Claus
Events name are published here so they can be read and improved through pull requests, not reused
elsewhere without permission.
