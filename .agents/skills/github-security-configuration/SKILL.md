---
name: github-security-configuration
description: "Use when auditing or editing SECURITY.md, issue templates, Dependabot, dependency review, CodeQL or secret-scanning settings, repository security settings, or GitHub Actions workflow hardening."
---

# GitHub security configuration

## When to use this

Use this skill for `.github/SECURITY.md`, `.github/ISSUE_TEMPLATE/`,
`.github/dependabot.yml`, `.github/workflows/`, GitHub security settings,
or supply-chain features such as CodeQL, secret scanning, dependency
review, dependency graph, SBOM export, attestations, and rulesets. Pair
with `bsd-compatibility-and-build` for build/CI facts and
`utility-regression-and-manpages` for docs and tests.

## Repository facts

- Repository: `daviduhden/openutils`, public, owned by a personal account,
  default branch `main`, no releases or tags.
- Languages: C23 production code, Perl and POSIX shell test/tooling
  scripts, YAML workflows. There are no package manifests or lock files.
- External runtime/build dependencies are system packages: a C23 compiler,
  libc, `ncursesw`, and for `doasedit`, OpenBSD `doas` and base tools.
  Tests need Perl 5 with `IO::Pty`.
- The only Dependabot ecosystem present is `github-actions`. Never invent
  manifests, lock files, or ecosystems to make GitHub features appear.
- `.github/SECURITY.md` is the public policy; GitHub Private Vulnerability
  Reporting is enabled and is the preferred channel:
  `https://github.com/daviduhden/openutils/security/advisories/new`.
  `.github/ISSUE_TEMPLATE/config.yml` exposes that link and keeps blank
  issues enabled for ordinary reports. Never invent an email address,
  response deadline, supported release, or bug bounty.
- Published advisories live at
  `https://github.com/daviduhden/openutils/security/advisories`. Use GitHub
  repository advisories for private collaboration and CVE requests when
  appropriate, but never publish an advisory or request a CVE without
  explicit authorization.
- `docs/github-security.md` records verified remote settings and pending
  administrative actions. Keep it aligned with `.github/` changes.

## Workflow hardening rules

- All workflows are manual-only (`workflow_dispatch`). Never add
  `pull_request`, `push`, `schedule`, or other automatic triggers without
  an explicit policy change from the maintainer.
- Start with top-level `permissions: {}` and grant `contents: read` per
  job only when checkout or the GitHub API needs it. Avoid write scopes
  unless a workflow has a documented purpose and protection.
- Pin every external action to a full 40-hex commit SHA with a trailing
  `# vX.Y.Z` comment. Keep the pin map in `AGENTS.md` current, verify the
  upstream release and immutable commit, and let Dependabot update the pin
  and comment together. Use `persist-credentials: false` on checkout.
- Never use `pull_request_target` with untrusted checkout code, expose
  secrets to forks, or interpolate untrusted event/input data directly into
  `run:` scripts. Pass values through `env` when a script needs them.
- Set reasonable `timeout-minutes` and concurrency groups keyed by Git ref
  rather than `github.run_id`; never use a unique run id as the group if
  cancellation is intended. Do not add secrets or environments to the
  existing workflows; they need none.
- CodeQL default setup is enabled remotely for `actions` and `c-cpp`.
  Do not add `.github/workflows/codeql.yml` or
  `.github/codeql/codeql-config.yml` while default setup is enabled.
  Advanced setup requires disabling default setup first and must not run
  alongside it.
- Dependency review is the manual `dependency-review.yml` workflow with
  `base-ref`/`head-ref` inputs. Keep license checks disabled because the
  project has no license policy, and do not make it a required check.
- Secret scanning and push protection are enabled. Non-provider patterns
  are disabled; validity checks are unavailable for this user-owned public
  repository. Never add real credentials to fixtures, examples, docs, or
  logs; use GitHub Actions secrets only when a future workflow genuinely
  requires them.
- No release artifacts or tags exist, so artifact attestations, build
  provenance, checksum publication, and generated SBOM publication are not
  implemented. The GitHub dependency graph SBOM export only reports
  detected dependencies (currently actions and the repository itself).

## Procedure

1. Check existing `git status` and diff; do not overwrite unrelated work.
2. Inspect `.github/` and the relevant workflow files, and read the
   current GitHub documentation before relying on feature availability or
   plan eligibility. Verify remote state with read-only `gh api` calls
   only when authorized.
3. Make the smallest local change that fits the project: security policy,
   issue chooser link, Dependabot for real ecosystems, manual workflow
   hardening, or docs. Do not add generic templates or unnecessary tools.
4. Separate local file changes from remote administrative actions. Never
   execute remote changes, advisory publications, or CVE requests without
   explicit authorization; document exact UI steps and `gh api` commands
   in `docs/github-security.md` instead.
5. Validate YAML syntax with `actionlint .github/workflows/*.yml` and
   `yamllint` on the changed YAML files, check action pin SHAs against
   upstream, review effective permissions and triggers, and check links.
6. Update `AGENTS.md` or this skill when paths, remotes, pin SHAs, or
   policies change, then run the agent-knowledge gate.

## Validation

```sh
actionlint .github/workflows/*.yml
yamllint .github/workflows/*.yml .github/dependabot.yml .github/ISSUE_TEMPLATE/config.yml
git diff --check
perl scripts/validate-agent-knowledge.pl --scope worktree
prove tests/agent_knowledge_validator/test_validator.pl
```

Do not claim a remote feature works from a local file alone. Local YAML and
`actionlint` checks do not run GitHub-hosted workflows, CodeQL default setup,
secret scanning, or ruleset enforcement.

## Common problems

- Adding an automatic trigger because a generic security feature expects
  one; this repository deliberately keeps workflows manual.
- Adding `codeql.yml` while CodeQL default setup is already active; that
  creates conflicting configurations.
- Expecting `dependabot.yml` to enable Dependabot alerts or security updates;
  those are separate repository settings.
- Mentioning a security email, support window, or response SLA that the
  maintainer never established.
- Disabling license checks in dependency review only to re-enable them
  later without a project license policy.
- Treating the dependency graph SBOM as covering C system libraries when it
  only shows detected manifests/workflows.
- Adding a package-manager ecosystem or lock file that the project does not
  use.

## References

- `.github/SECURITY.md`
- `.github/ISSUE_TEMPLATE/config.yml`
- `.github/dependabot.yml`
- `.github/workflows/*.yml`
- `docs/github-security.md`
- `AGENTS.md` (pin map and repository policy)

## Maintenance & Continuous Learning

Whenever this skill is used to change repository configuration, review it
after the implementation. Update verified remote status, pin SHAs, workflow
rules, validation commands, and administrative steps when they change, and
remove obsolete or contradictory guidance. Review `AGENTS.md` and related
skills; run `perl scripts/validate-agent-knowledge.pl --scope worktree` and
`git diff --check`. Automated checks validate structure and references, not
semantic accuracy; report the synchronization outcome.
