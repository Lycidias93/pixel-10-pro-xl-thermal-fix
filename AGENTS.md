<!-- LYCIDIAS93_OWNER_REPO_MAINTENANCE_ADAPTER_V1_START -->
# Repository Agent and Connector Policy

## Canonical owner policy

Before repository maintenance work, read and apply:

`Lycidias93/heimnetz-geraete@main:shared/github_owner_repo_maintenance_policy_v1.txt`

This adapter applies to this repository and every target branch. The target branch is repository state; the owner policy is the connector authorization source.

## Connector class

`ConnectorClass=repo-maintenance`

ChatGPT and Codex Desktop may read, search, audit and maintain this repository. Allowed write scope includes documentation, repository hygiene, source code, tests, fixtures, examples, non-secret configuration, CI/workflows, dependencies/lockfiles, refactors, issue/PR maintenance and justified repository-file deletion.

## Write and merge contract

- PRAGMATIC_PRIVATE_ENGINEERING: private hobby-scale work, KISS/YAGNI, smallest sufficient solution; checks, rollback and documentation proportional to actual impact.
- Resolve the current target branch and live server rules. Use the shortest permitted publish route; use branch/PR when actually required, including protected branches. For native connectors the current owner authorization in `shared/github_connector_unrestricted_owner_authorization_v1.txt` applies.
- Batch changes; use focused functional verification. No routine file matrix, extra issue, optional provider review or extra CI cycle for small changes.
- Resolve actual review findings and required server checks; task-level GO covers publication without a second generic prompt. Read back the published state. Clean up only the verified task-owned branch if applicable.

## Hard boundaries

Do not bypass branch rules, approvals, identity, privacy, integrity or actual safety requirements. No force-push/history rewrite, unrelated changes, secret exposure or unauthorized release/host/runtime/network changes. The current canonical owner policy governs the action and supersedes old blanket adapter wording.

Repository-specific architecture, style, test and safety instructions remain binding. They may not silently downgrade owner-authorized documentation, audit or repository maintenance to read-only.
<!-- LYCIDIAS93_OWNER_REPO_MAINTENANCE_ADAPTER_V1_END -->
