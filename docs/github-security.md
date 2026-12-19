# GitHub security configuration

This document records the repository-side security integration and the
settings that can only be changed in GitHub. Local configuration lives in
`.github/SECURITY.md`, `.github/ISSUE_TEMPLATE/config.yml`,
`.github/dependabot.yml`, and the workflows under `.github/workflows/`.

## Implemented in the repository

- `SECURITY.md` documents supported versions, scope, private vulnerability
  reporting, coordinated disclosure, advisories, and dependency policy.
- The issue chooser links to GitHub Private Vulnerability Reporting and
  keeps blank issues available for ordinary bug reports.
- `dependabot.yml` enables version updates for the `github-actions`
  ecosystem. This is the only supported package ecosystem detected in the
  repository; there are no language package manifests or lock files.
- `dependency-review.yml` provides a manual, dispatch-only dependency
  review for a supplied `base-ref`/`head-ref` pair. License checks are
  disabled because the project defines no license policy.
- All workflows are manual (`workflow_dispatch`), grant no top-level
  permissions, grant `contents: read` only to the job that needs it, pin
  third-party actions to full commit SHAs, and disable credential
  persistence in `actions/checkout`.

## Verified remote state

These values were read with the GitHub API during the audit:

- Repository: `daviduhden/openutils` (public, personal repository).
- Private vulnerability reporting: enabled.
- Dependabot alerts and Dependabot security updates: enabled.
- Dependency graph: enabled; the exported SPDX SBOM lists the repository
  and its GitHub Actions dependencies.
- CodeQL default setup: configured for `actions` and `c-cpp`, default
  query suite, weekly schedule. Do not add a CodeQL advanced-setup workflow
  or CodeQL configuration file while default setup is enabled.
- Secret scanning and push protection: enabled. Non-provider patterns are
  disabled.
- Secret scanning validity checks: disabled and not available for a
  user-owned public repository; official documentation limits them to
  organization-owned repositories with GitHub Secret Protection.
- Actions permissions: all actions allowed, SHA pinning not required,
  default workflow token permissions are read-only.
- Branch protection and repository rulesets: none configured.
- Releases and tags: none.

## Administrative steps

These changes require repository administration and were not applied
automatically. Review each one before running it.

### Enable generic secret scanning patterns

This enables non-provider patterns such as private keys and connection
strings in addition to partner patterns:

```sh
gh api --method PATCH repos/daviduhden/openutils --input - <<'EOF'
{
  "security_and_analysis": {
    "secret_scanning_non_provider_patterns": {
      "status": "enabled"
    }
  }
}
EOF
```

### Require full-length action SHAs

All current actions are already pinned to full commit SHAs. Requiring pinning
prevents a future unpinned tag reference from running:

```sh
gh api --method PUT repos/daviduhden/openutils/actions/permissions \
  --input - <<'EOF'
{
  "enabled": true,
  "allowed_actions": "all",
  "sha_pinning_required": true
}
EOF
```

Optionally restrict allowed actions after verifying that CodeQL default
setup and Dependabot continue to work. The allowlist must include GitHub-owned
`actions/*` and the pinned `vmactions/openbsd-vm` action:

```sh
gh api --method PUT repos/daviduhden/openutils/actions/permissions \
  --input - <<'EOF'
{
  "enabled": true,
  "allowed_actions": "selected",
  "sha_pinning_required": true
}
EOF
gh api --method PUT repos/daviduhden/openutils/actions/permissions/selected-actions \
  --input - <<'EOF'
{
  "github_owned_allowed": true,
  "verified_allowed": false,
  "patterns_allowed": [
    "vmactions/openbsd-vm@*"
  ]
}
EOF
```

### Protect the default branch

The project has a single maintainer and manual-only CI, so requiring pull
requests, approvals, or status checks would obstruct legitimate maintenance.
Deletion and force-push protection do not block ordinary pushes:

```sh
gh api --method POST repos/daviduhden/openutils/rulesets --input - <<'EOF'
{
  "name": "Protect main",
  "target": "branch",
  "enforcement": "active",
  "bypass_actors": [],
  "conditions": {
    "ref_name": {
      "include": ["~DEFAULT_BRANCH"],
      "exclude": []
    }
  },
  "rules": [
    {"type": "deletion"},
    {"type": "non_fast_forward"}
  ]
}
EOF
```

If version tags are introduced later, add a tag ruleset protecting release
tags against deletion and non-fast-forward updates.

## Verification commands

```sh
gh api repos/daviduhden/openutils --jq '.security_and_analysis'
gh api repos/daviduhden/openutils/code-scanning/default-setup
gh api repos/daviduhden/openutils/actions/permissions
gh api repos/daviduhden/openutils/actions/permissions/workflow
gh api repos/daviduhden/openutils/rulesets
gh api repos/daviduhden/openutils/dependency-graph/sbom
```

Local configuration checks:

```sh
actionlint .github/workflows/*.yml
yamllint .github/workflows/*.yml .github/dependabot.yml .github/ISSUE_TEMPLATE/config.yml
```

## Not applicable yet

The project does not publish release archives, binaries, or packages, so
artifact attestations, build provenance, checksums, and generated SBOM
publication have no release target. Revisit them when a release process is
introduced. The dependency graph's built-in SBOM export is available on
GitHub and is limited to the GitHub Actions dependencies it can detect.
