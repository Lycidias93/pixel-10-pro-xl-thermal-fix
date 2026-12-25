<!-- LYCIDIAS93_OWNER_REPO_MAINTENANCE_ADAPTER_V1_START -->
# Repository Agent and Connector Policy

## Canonical owner policy

Before repository maintenance work, read and apply:

`Lycidias93/heimnetz-geraete@main:shared/github_owner_repo_maintenance_policy_v1.txt`

This adapter applies to `Lycidias93/pixel-10-pro-xl-thermal-fix` and every target branch.

## Connector class

`ConnectorClass=repo-maintenance`

ChatGPT and Codex Desktop may read, search, audit and maintain this repository. Allowed write scope includes documentation, repository hygiene, source code, tests, fixtures, examples, non-secret configuration, CI/workflows, dependencies/lockfiles, refactors, issue/PR maintenance and justified repository-file deletion.

## Write and merge contract

- Verify the current target branch and repository-specific rules.
- Create a dedicated work branch from exactly that target branch.
- Declare scope, file matrix, risk, tests/guards and rollback.
- Commit, push and open a pull request after PASS.
- Task-level user GO authorizes merge after final base/head/diff/check/conflict/review/PR reverify; no second merge prompt.
- Cross-repo work uses one branch and pull request per repository.

## Clean integration history contract

- Exploratory or device-test branches may contain iterative fixes, temporary diagnostics and many small commits.
- Once a non-trivial feature is proven and its scope is frozen, do not merge the exploratory branch directly into the target branch.
- Create a fresh integration branch from the latest target branch and reconstruct only the final change set into approximately one to four logical commits.
- Do not force-push or rewrite protected/shared history. Reconstruct the final commits on the new integration branch.
- Remove temporary builders, traces, generated artifacts and obsolete intermediate code before final review.
- Rerun all required CI on the exact cleaned integration head. Repeat final device verification on that exact head for runtime, installation, boot or hardware-dependent changes.
- Evidence from the exploratory head does not authorize merging a different reconstructed head.
- Reverify base, head, changed-file matrix, checks, conflicts, reviews and PR metadata before merge.
- Merge only the cleaned integration branch, then reverify the target and clean up eligible task branches under the cleanup policy.
- A genuinely trivial documentation-only or single-commit maintenance change may use one short-lived branch directly when it has no exploratory history and passes all applicable checks.

The detailed workflow and checklist are canonical within this repository at `docs/DEVELOPMENT_WORKFLOW.md` and `.github/pull_request_template.md`.

## Hard boundaries

No direct target-branch write, force-push/history rewrite, release/tag/publish, branch deletion, repository/branch settings, webhooks, environments, secrets, credentials, deploy keys or host/runtime/network changes.

Repository-specific architecture, style, test and safety instructions remain binding. They may not silently downgrade owner-authorized documentation, audit or repository maintenance to read-only.
<!-- LYCIDIAS93_OWNER_REPO_MAINTENANCE_ADAPTER_V1_END -->

# V3 Architecture & Anti-Bloat Guidelines (Binding)

V3 exists to keep this module **lean, readable, and easy to maintain** after V2 grew to 240+ files and 17k+ lines. Every agent working on `v3` MUST follow these rules strictly.

## 1. Hard Anti-Bloat Rules

- **No WebUI:** Do NOT add WebUI servers, HTML/JS/CSS assets, `webroot/`, `webui.lock`, KsuWebUI bridges, localhost daemons, or notification systems (`ntfy`). Volume-button menus (`ui_menu` in `tools/common.sh`) are the sole interactive UI.
- **No Script Proliferation:** Do NOT create separate scripts for every action (no `enable-*.sh`, `disable-*.sh`, `install-*.sh`, `reinit-*.sh`, `materialize-*.sh`, `status-*.sh`, or `*-menu.sh` sprawl). Group related operations as **functions inside one consolidated library**:
  - `tools/common.sh` — device-agnostic helpers, family dispatcher, volume-key UI, 3-strike Bootguard, badge writer.
  - `tools/recovery.sh` — thermal & recovery patching, sparse/no-overlay materialization, OTA check.
  - `tools/memory.sh` — ZRAM 100% (`lz77eh` on Tensor G5 / `lz4` on Tensor G6), optional Emerald Hill devfreq max-freq lock, `vm.page-cluster=0`, LMKD 1%.
- **No Redundant Plumbing:** Do NOT add multi-file JSON/TSV validation manifests, debug-bundle ZIP collectors, `deprecated/` folders, `dev_tools/` sprawl, or extra CI workflows. Keep runtime state minimal (`config.env`, `guard/recovery-state.env`, `guard/pending_boot`, `guard/fail_count`, `guard/v3.log`), ONE CI workflow (`.github/workflows/v3-ci.yml`), and ONE test script (`tests/test-v3.sh`).
- **No Extra Binaries or Non-Shell Runtimes:** `tools/resetprop-rs` is the only allowed binary. Do not add Python scripts or additional compiled binaries.

## 2. Family-Dispatched Architecture

- `tools/common.sh` MUST remain **100% device-agnostic**. Never hardcode family-specific menus, options, or badge text in `tools/common.sh`, `customize.sh`, `action.sh`, `post-fs-data.sh`, or `service.sh`.
- `tools/common.sh` dispatches via `device_family()` and `load_family()` to `tools/families/<family>.sh` (currently `tools/families/pixel10.sh` and `tools/families/pixel11.sh`).
- Each Pixel family script MUST implement the standard family contract:
  - `family_label`
  - `family_install_menu` / `family_install_apply`
  - `family_action_menu` / `family_status` / `family_badge_description`
  - `family_post_fs_data` / `family_has_active_overlay`
  - `family_service_early` / `family_service_verified`
- **Adding a new Pixel family:** Add its codenames to `device_family()` in `tools/common.sh`, create `tools/families/<family>.sh`, and add regression tests in `tests/test-v3.sh`. Do not modify existing families' scripts or bloat root entrypoints.

## 3. Runtime Safety, Defaults & Style

- **POSIX `/system/bin/sh` + Toybox + LF:** Every `.sh` file must use LF line endings and pass `sh -n`. Avoid bashisms (`[[ ]]`, arrays, `source`, non-POSIX flags).
- **Installer Defaults:** All options default to **Stock (`OFF`)** on fresh install **except ZRAM 100%** (default `ON`).
- **Sparse / Stock-No-Overlay & Fail-Closed OTA:** Only materialize genuinely modified files (`0755` dirs, `0644` files). When thermal/recovery options are Stock, mount zero thermal files. On OTA or validation mismatch, fail closed to Stock without affecting ZRAM.
- **Manager Badges (`module.prop`):** Keep badges concise and icon-first (`🟢`/`🟡`/`🔴`/`⚪` with `·` separators). Show only top-level feature badges (e.g., Recovery · Thermal · ZRAM) — do not add sub-option badges like PageCluster or LMKD.
- **Bootguard:** Keep the lightweight 3-strike Bootguard in `tools/common.sh` (`bootguard_evaluate` / `bootguard_arm` / `bootguard_pass`).

## 4. Required Verification

- Run `sh tests/test-v3.sh` and confirm 0 failures before committing any change.
- Packaging stays in `.github/workflows/v3-ci.yml` using `actions/upload-artifact@v7` with `archive: false` so `.zip` and `.sha256` download directly without outer re-zipping.

## 5. Codebase Map Maintenance (`scratch/CODEBASE_MAP.md`)

- **Read first in new chats:** Read `scratch/CODEBASE_MAP.md` for the directory tree, feature-to-files lookup index, and file-by-file functional reference instead of scanning/grepping the whole repository.
- **Keep synchronized on changes:** Whenever any tracked script, family module, test, config, or CI file is added, renamed, deleted, or significantly repurposed, update its entry in `scratch/CODEBASE_MAP.md` (directory tree, feature-to-files table, and file-by-file reference).
- **Never commit `scratch/`:** `scratch/` is intentionally listed in `.gitignore` — do not run `git add -f` on `scratch/CODEBASE_MAP.md` or any other file under `scratch/`.
