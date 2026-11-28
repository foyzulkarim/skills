# Configuration & Dependencies Check

_Read `_protocol.md` first._

**Scope:** package.json, lock files, .env files, config files, CI/CD configs, Dockerfiles.
**Report section title:** `Configuration & Dependencies`

## Severity Calibration

- 🔴 Critical: Known CVE in added/updated dependency
- 🟠 High: Unmaintained dependency added, lock file out of sync with package.json, new required env var not documented
- 🟡 Medium: New optional env var not documented, new dep added without size/license check
- 💭 Low: Minor config improvement, optional hardening
- ⚠️ Manual: Cannot verify from code — developer must check (e.g., CVE database, runtime behavior of config)

**This check owns env var documentation, new env vars in all environments, vulnerable dependency versions, and the bundle size of a new dependency.** The documentation, migration, security, and performance checks do not flag them.

**Owned by other checks — do not flag them here:** hardcoded secrets (security); removed or renamed env vars (migration).

## Focus Areas

### Environment Variables

- New env vars are documented (README, .env.example, or config docs)
- Default values are appropriate and safe (not dev-only defaults leaked to prod)

### Configuration Files

- Changes cover all environments (dev, staging, prod) consistently
- No dev-only settings leaked to production config
- Default values are explicitly stated and documented

### New Dependency Additions

For each new dependency added:
- **Size impact:** What is the bundle/install size? Is it proportionate to the value?
- **Maintenance status:** Is it actively maintained? Last release date? Open issues?
- **License compatibility:** Is the license compatible with the project (MIT, Apache 2.0 vs GPL)?
- **Known CVEs:** Check if the version has any known vulnerabilities
- **Necessity:** Could this functionality be achieved with an existing dependency or standard library?

### Dependency Version Updates

- Are the changelog/release notes for the updated version checked for breaking changes?
- Is the update a patch, minor, or major bump? Major bumps require closer scrutiny
- Are there any breaking changes that affect the current usage?

### Lock File Consistency

- Lock file (package-lock.json, yarn.lock, pnpm-lock.yaml) is committed and up to date
- Lock file changes are consistent with package.json changes (no phantom additions)

### Build Configuration & CI/CD

- New build steps or config changes don't introduce obvious inefficiencies
- CI/CD pipeline impacts are considered (new environment variables needed in CI?)
- Docker/container config changes are consistent and correct

## Check-Specific Rules

- False-positive addition: an "unmaintained" dependency may be a stable, complete library (e.g., `mime-types`) that legitimately doesn't need frequent updates.
- For each new or updated dependency: assess size impact, maintenance status, and risk level.
- Checklist protocol addition: per new dependency — size, maintenance, license, CVE; per updated dependency — breaking change scan; plus env var docs and lock file consistency.

## Comment Guidance

- For dependency risks: include specific details (license name, last publish date, CVE ID).
