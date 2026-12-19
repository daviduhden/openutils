# Security Policy

## Supported versions

This repository does not currently publish tagged releases or maintenance
branches. Security fixes are prepared against the current `main` branch.

| Version | Supported |
| --- | --- |
| `main` (latest commit) | Yes |
| Older commits and untagged snapshots | No |

If the project later introduces versioned releases, this table must be
updated to identify the supported release lines.

## Scope

This policy covers the source code, build files, tests, and GitHub Actions
workflows in this repository, including `compat/`, `doasedit/`, `ee/`,
`tree/`, and `truncate/`.

Deployment-specific configuration is outside the repository's control.
This includes the local `doas.conf` policy, operating system packages
such as `ncursesw` and Perl `IO::Pty`, and downstream packaging. Report
issues in those components to their maintainers; report privately here
if the repository interacts with them in a way that creates or amplifies
a security issue.

## Reporting a vulnerability

Use GitHub Private Vulnerability Reporting:

**https://github.com/daviduhden/openutils/security/advisories/new**

This channel is private and is visible only to the repository maintainers
and the reporter. Do not report security vulnerabilities in public
issues, pull requests, discussions, or comments.

Please include the information needed to understand and reproduce the
issue:

- the affected utility, file, commit, or branch;
- the operating system, compiler, libc, and relevant dependency versions;
- a clear description of the vulnerability and its security impact;
- reproduction steps or a minimal proof of concept;
- any suggested fix or mitigation;
- whether the issue was also reported upstream or elsewhere.

Remove credentials, private keys, tokens, personal data, and other
sensitive material from the report. If a credential may have been
exposed, revoke or rotate it before submitting the report.

If the private reporting form is unavailable, open a minimal public issue
asking for a private contact channel without including vulnerability
details, exploit steps, or sensitive data.

## Coordinated disclosure

Maintainers will review reports privately, confirm scope, prepare and
validate a fix, and coordinate disclosure through a GitHub Security
Advisory. The project does not promise a fixed response time or disclosure
deadline. Reporters are asked not to disclose the vulnerability publicly
until a fix or advisory is ready and disclosure has been coordinated with
the maintainers.

When a fix is ready, maintainers will:

1. Create or update a draft repository security advisory.
2. Prepare and validate the fix privately, using a temporary private fork
   when collaboration is needed.
3. Identify affected and fixed versions or commits.
4. Request a CVE identifier through GitHub Security Advisories when
   appropriate.
5. Publish the advisory with the fix, affected versions, credits, and
   any required mitigations.
6. Ensure release notes or project documentation reference the advisory
   when the project adopts versioned releases.

Sensitive information must not be posted in public issues, pull requests,
CI logs, comments, or documentation before coordinated disclosure.
Security advisories are published only by maintainers after review.

## Published advisories

Published security advisories for this repository are listed at:

**https://github.com/daviduhden/openutils/security/advisories**

## External dependencies

The project has no vendored package-manager dependencies or lock files.
Runtime and build dependencies are provided by the host operating system:
a C23 compiler, libc, `ncursesw`, and for `doasedit`, the OpenBSD `doas`
and base utilities. The test suite also requires Perl 5 with `IO::Pty`.
GitHub Actions used by the workflows are pinned to full commit SHAs and
are monitored for updates through `.github/dependabot.yml`.

The GitHub dependency graph records the action dependencies present in the
repository; C system dependencies are tracked through the target operating
system's package management rather than through an artificial manifest.
Report upstream dependency vulnerabilities to the upstream project. If a
upstream issue exposes users of this repository, a private report here is
still welcome.
