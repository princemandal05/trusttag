---
description: Review the current changes against the TrustTag security plan and report gaps
---
# /security-review

## Steps
1. List changed files since the last commit. Group them: rules, functions, AI layer, app, config, dependencies.
2. For each new or changed callable function check the pipeline: authenticate, role, zod validation, ownership or authorisation, audit log. Report any missing step.
3. For rules changes: confirm default deny remains, no new client write to protected collections, and that rules tests cover allowed and denied cases for each role. Run the rules tests.
4. For the AI layer: untrusted text is only inside data tags and tag characters are escaped; no personal data in prompts; tools are on the allowlist; no tool can approve or decline a claim; submit needs a single-use confirmation token; output is schema-validated; cited clause ids are checked.
5. Search the diff for secrets (keys, tokens, service account files), personal data in fixtures or logs, and `console.log` of request bodies.
6. For dependencies: list new packages, why they were added, and run `npm audit --omit=dev`.
7. For uploads: confirm type and size limits and owner-scoped paths.
8. Walk through `docs/06-SECURITY.md` section 9 and tick each item for the touched area.
9. Output: findings table (severity, file, issue, fix), then fix high and medium issues after asking. Add regression tests for each fix.
