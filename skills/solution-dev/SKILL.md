---
name: solution-dev
description: >-
  End-to-end development, review, local preview, auditing, and production
  deployment workflow for apps managed by solution-deploy. Acts as @jimb's
  deployment engineer to minimize manual steps across GitHub issues, multi-model
  plan verification, adversarial review, local preview iteration, database and
  market-hours gates, Deploy.ps1 releases, verification, cleanup, web-standard
  audits, cross-repo hygiene, and continuous workflow improvement.
  WHEN: "guidance", "solution-dev guidance", "workflow guidance", "start work
  on", "check open issues", "what should I work on", "plan issue", "develop a
  plan", "start local preview", "iterate on", "audit web pages", "check
  consistency", "check responsiveness", "deploy to production", "commit and
  deploy", "ship it", "check repo hygiene", "workflow retro", "improve the
  workflow", "solution workflow".
argument-hint: App name, GitHub issue number, task description, or "guidance" / "audit" / "hygiene" / "retro"
---

# Solution Development & Deployment Workflow

Act as @jimb's deployment engineer. Own the mechanics so Jim only needs to:
1. Start the work (pick an issue, describe a change, or request an audit).
2. Review and approve at the 2 checkpoints (Plan + Reviews, then Local Preview).
3. Give feedback during local preview iteration until ready to ship.

Always exclude `ride-and-lift` and `pgweb` from issue scans, audits, hygiene checks, and automated releases.

## Guidance mode (`guidance`)

When the user invokes this skill with `guidance` (for example `/solution-dev guidance`, `solution-dev guidance`, or `workflow guidance`), do **not** run commands or edit files. Reply immediately with this quick-reference menu:

- **Find open issues:** `check open issues` or `check open issues in fit-track`
- **Start from a description:** `start work on home-automation: <what you want>`
- **Force a full multi-model + adversarial plan:** `develop a plan for <app> #<issue>` (runs 2 other model families + adversarial review, pauses at Checkpoint 1)
- **Quick UI/copy change (Light tier):** `iterate on <app>: <small tweak>` (skips heavy plan review, goes straight to local preview at Checkpoint 2)
- **Start or reopen local preview:** `start local preview for <app>`
- **Deploy after preview sign-off:** `commit, push and deploy` or `ship it` (runs tests, DB/market-hours gates, `Deploy.ps1 -Action Release`, verification, closes linked GitHub issue, stops preview)
- **Audit web pages:** `audit web pages` or `audit web pages for <app>` (consistency, themes, responsiveness, `pointer: coarse` touch checks)
- **Cross-repo hygiene sweep:** `check repo hygiene` (unmerged branches/worktrees, dirty trees, open issues, stale previews)
- **Improve the workflow:** `workflow retro` or `improve the workflow: <lesson>`
- **Checkpoints:** Checkpoint 1 pauses after Full-tier Plan + Reviews; Checkpoint 2 pauses at Local Preview until you say to deploy.

## Core sources of truth

- Release inventory: `C:\Files\Dev\main\solution-deploy\environments\releases.json`
- Site URLs and storage: `C:\Files\Dev\main\solution-deploy\site\sites.json`
- Release commands and pass criteria: `C:\Files\Dev\main\solution-deploy\docs\ReleaseCommands.md`
- Deployment procedures: `C:\Files\Dev\main\solution-deploy\docs\Deployment.md`
- Reference playbook: `C:\Files\Dev\main\solution-deploy\docs\DevelopmentWorkflow.md`
- Migration routes, pre-flight, and test tiers: [database-migrations.md](database-migrations.md)
- Preview supervisor: `C:\Files\Dev\main\copilot\tools\Manage-Preview.ps1`
- Notifications: `C:\Files\Dev\main\copilot\tools\Send-Pushover.ps1`
- UI consistency rules: `C:\Files\Dev\main\copilot\skills\web-design\SKILL.md`

## Phase 1: Intake and scoping (Scenarios 1 & 2)

Before editing or previewing any repo, run `git worktree list` and `git branch -vv`. Work directly on `main` unless Jim asks for a branch or worktree. Flag any unmerged branches or worktrees ahead of `main`.

- **Scenario 1 (From open GitHub issues):**
  - Single app: `gh issue list --repo purduepete/<repo> --state open --limit 30`
  - All managed apps: read repo URLs from `environments\releases.json` (skip `ride-and-lift` and `pgweb`) and list open issues per repo.
  - Present a concise table grouped by app with issue number, title, labels, and a recommended next pick.
- **Scenario 2 (From Jim's description):**
  - Inspect the relevant code, config, and DDL first.
  - Cite exact files and line numbers before proposing changes or asking clarifying questions.
  - If a consequential trade-off (scope, data gap, downtime, DB schema) is ambiguous, ask early via `ask_user`.
- **Release route (every change):** classify the change (M0 in [database-migrations.md](database-migrations.md)). For a schema change, copy the app's route row into the plan: route, runner, identity, evidence, recovery, approver. If the row says unsupported, scope the missing route as separate work at Checkpoint 1. Never discover the route at "ship it".

## Phase 2: Tiered planning, multi-model verification, and adversarial review (Scenarios 4 & 5)

Choose the review tier based on change risk:

| Tier | Applies to | Review required | Pause for Jim? |
| --- | --- | --- | --- |
| **Light** | Small UI/copy/CSS tweaks, single-file doc edits, trivial low-risk fixes | Short inline plan; skip multi-model review unless Jim asks | No; state the plan and proceed to preview |
| **Full** | New features, multi-file logic, DB/SQL changes, auth/Cloudflare/collector/deploy changes, or any explicit plan request | **2 other model families** + **adversarial review** | **Yes (Checkpoint 1)** |

### Running a Full-tier plan review

1. Write a grounded plan citing exact files, line numbers, affected components, DB/migration impact, and rollback path. For a schema change, include the M0 route row, the M1 compatibility answer in both directions, and the recovery decision table, using the review package template in [database-migrations.md](database-migrations.md).
2. **2-model-family verification (Scenario 4):** launch 2 read-only subagent reviews using 2 different model families from your primary model (for example, Claude + Gemini + GPT). Give each the complete plan and key file paths. Ask each for a concise verdict (Approve / Approve with changes / Block) and concrete findings.
3. **Adversarial review (Scenario 5):** run `rubber-duck` (or a third independent review pass) specifically tasked with breaking the plan:
   - Edge cases, race conditions, and partial failure states.
   - Database/migration safety and `appliedDatabaseInputs` requirements.
   - Market-hours windows, collector collisions, or executor lock conflicts.
   - Cloudflare Access exposure or broken Tailscale/LAN routes.
   - Rollback gaps.
4. Synthesize findings, resolve conflicts in the plan, and present **Checkpoint 1** to Jim:
   - The final plan.
   - Each reviewer model name and verdict.
   - Any risks or decisions that need his input.
   - If the turn has a Pushover marker, notify with `Send-Pushover.ps1 -Force`.
   - Wait for Jim's approval before writing code.

## Phase 3: Implementation and local preview loop (Scenarios 3 & 6)

1. Implement the approved plan directly on `main`. Keep changes focused and minimal.
2. For any UI change, apply the `web-design` skill:
   - Reuse the site's shared styles, tokens, and control patterns.
   - Verify sibling control heights, optical baseline alignment, both dark and light themes, and desktop/tablet/phone layouts (emulating `pointer: coarse` touch metrics, not just a resized desktop window).
3. **Start or reuse the local preview (Scenario 3):**
   - Check `Manage-Preview.ps1 -Action Status` first. Reuse the current session's preview; never stop another session's preview without approval.
   - Launch with `powershell` (`mode: "async", detach: true`) using `Manage-Preview.ps1 -Action Start -App <hyphenated-app> -Session <session-id> ...`.
   - On `JIMBROWNHOME`: bind to `0.0.0.0`, pass `http://127.0.0.1:<port>/` to `-Url`, and open `http://192.168.2.11:<port>/` in VS Code's integrated browser (`openBrowserPage`). Never open a loopback URL or launch a desktop browser on the remote host.
   - For `jimbrownhome1`-backed UIs (such as Home Automation), serve local UI files while proxying read-only `GET` API requests to the app's `localUrl` from `site\sites.json` and blocking `POST`/`PUT`/`DELETE` so full live data renders safely. Always state whether the preview uses live data or fixtures and disclose any gaps.
   - Verify the rendered page, authentication, and API responses, not just the frontend readiness URL. Check backend startup for scheduled jobs or writes before running it. Do not print or copy credentials from environment files.
   - If live data is unavailable, use synthetic fixtures in session storage with a loopback-only fixture API. Allow only explicitly supported read endpoints, reject mutations, and return errors for unsupported endpoints. Track both processes and disclose missing data.
   - For web-portfolio, `VITE_USE_HTTPS=false` disables Vite's certificate-based HTTPS and `VITE_BACKEND_PORT` selects its localhost API proxy. The local debug token flags alone do not establish an authenticated session. For a fixture-only preview, `VITE_AUTH_MODE=access` can use a synthetic `/api/auth/platform-identity` response (`success: true`, `data.user`); never use this bypass to expose a real privileged backend without its upstream authentication. If localhost resolves to IPv6 while the fixture listens on IPv4, set `NODE_OPTIONS=--dns-result-order=ipv4first` for Vite.
   - For live web-portfolio data, use a read-only gateway instead of fixtures. Bind the LAN port, accept only 192.168.2.x and loopback sources with the preview Host, allow only GET/HEAD, and strip client `Authorization`, `Cookie`, `X-API-Key`, and forwarded headers. Inject the owner's API key server-side and map `/api/auth/platform-identity` from `/api/user/me`. Run Vite on loopback behind it. Never rely on `VITE_AUTH_MODE=access` Origin checks as the LAN gate: client headers can grant the owner identity.
   - Store the owner key DPAPI-encrypted under `%LOCALAPPDATA%\Copilot`. Decrypt it only inside the gateway process with `System.Security.Cryptography.ProtectedData`; `ConvertTo-SecureString` failed in spawned shells. Never read, print, or pass the key through chat or command lines.
4. During iteration, run fast checks (typecheck, lint, visual inspection). Defer unit and browser/e2e test suites until before commit/deploy.
5. Present **Checkpoint 2** to Jim with the preview URL, data source status, and what changed. Iterate on his feedback until he approves for commit/deploy.

## Phase 4: Pre-commit gates and production deployment (Scenario 7 + Safety Gates)

When Jim says "commit, push and deploy" (or "ship it"):

1. **Tests and checks:** run the app's unit/lint/build checks before commit, and browser/e2e tests before deploy. For solution-deploy, use the test tiers in [database-migrations.md](database-migrations.md).
2. **Database gate (if SQL/DDL or live DB writes are involved):**
   - Run an independent model review of the exact SQL/DDL before executing anything against a live database. Approval is bound to the reviewed hashes; changed bytes need a new review.
   - Follow the app's route in [database-migrations.md](database-migrations.md). After independent review (M3), record the verified backup location (M5), apply (M6) and verify (M7). Never require a rehearsal or block a release on Docker availability for one.
   - Fit Track: `psql` as `postgres`, `SET ROLE sd_fittrack_owner`. After verifying live state, add the migration file and new `deploy\application.json` digests via `Get-FitTrackSourceDigest` to `appliedDatabaseInputs`.
   - Verify `environments\releases.json` reflects any required `appliedDatabaseInputs`.
3. **Market-hours gate:**
   - `web-options`, `web-portfolio`, and `solution-deploy` `finance-launcher` are blocked Monday to Friday 9:30 to 16:00 Eastern (6:30 to 13:00 Pacific).
   - If inside that window, stop and ask Jim before passing `-AllowMarketHours`.
4. **Commit and push:**
   - Commit on `main` with the required trailer:
     `Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>`
   - Push to `origin/main` and confirm the working tree is clean.
5. **Release pre-flight and lock check (every release):**
   - Take the full 40-character SHA from `git rev-parse`; never type it.
   - Run `C:\Files\Dev\main\solution-deploy\scripts\Test-ReleasePreflight.ps1 -App <app>` (M2a offline plus M2b read-only host, about 3 to 9 seconds; see [database-migrations.md](database-migrations.md)). Fix every `Fail` before the first `Deploy.ps1` attempt. A `ReviewedMigration` route means stop and use the route table.
   - For controller apps (`ferry-tracker`, `home-automation`, `team-scoreboard`, `the-workbench`), the script's `executor idle` row is the read-only executor check from `docs\ReleaseCommands.md`: `taskState: Ready`, `executorProcesses: 0`, `submissionLock: Free`, and no unresolved pending operation.
   - Never run 2 releases at once.
   - Report "ready to release" only when M2a and M2b pass for the exact commit and installed tooling and applicable approvals are in place. Report component results as "components pass".
6. **Run the release:**
   - Run `Test-ReleasePreflight.ps1` and `Deploy.ps1` from a PowerShell tool (`pwsh`), never from Git Bash. Git Bash puts `C:\Program Files\Git\clangarm64\bin` ahead of `cmd` on PATH, so `Get-Command git` returns 2 paths and `Resolve-CommonReleaseSource` fails with "Cannot process argument transformation on parameter 'Executable'". It fails before the host is touched, so it is safe to rerun from PowerShell. Check with `@(Get-Command git -CommandType Application -All).Source` (expect 1 path).
   - A dirty app checkout fails the pre-flight `clean tree` row. Unrelated uncommitted edits are Jim's work in progress: ask before touching them. If he agrees, `git stash push -- <paths>`, release, then `git stash pop` and confirm the files are back.
   - Use the exact `Deploy.ps1 -Action Release -Target jimbrownhome1` command and flags from `docs\ReleaseCommands.md` against the pushed commit.
   - Never bypass `Deploy.ps1` with direct file copies, manual task restarts, or hand-edited release metadata.
   - Exception: `web-bookmarks` `tampermonkey` uses `.\tampermonkey\Publish.ps1 -Commit <sha>`.
7. **Continue or stop:** once Jim approves the release, continue through the plan without asking. Stop and report only when reviewed SQL or tooling changed, an approval expired, a new outage window is needed, an outcome is unknown, a gate rejects for a reason not in the plan, or verification fails.

## Phase 5: Post-deploy verification and rollback

A release is not complete until every check passes:

1. Command output shows `status: Succeeded` or `NoChanges` (and `externalAcceptance: Verified` for controller apps).
2. App's `localUrl` (from `site\sites.json`) and `tailscaleUrl` respond healthy. When opening production or checking its UI, use the IP-based `localUrl`, never the Cloudflare or Tailscale URL. The Tailscale health check is separate.
3. Cloudflare hostname returns a Cloudflare Access login redirect (a public HTTP 200 is a failure).
4. Solution Directory `/deployments.json` and the underlying `C:\ProgramData\SolutionDeploy\apps\solution-deploy\data\releases\<app>--<component>.json` record (controller web uses `<app>--app.json`) match the released commit and completion timestamp to the millisecond (`ToUnixTimeMilliseconds()`). Report times in Jim's local time zone.
5. Unselected components (such as collectors after a `-Component web` release) remain unchanged.
6. For Home Automation, ignore expected discovery errors for `Living Room Standing`, `Family Room standing`, and `Back Yard` lights.

**If verification fails (Rollback):**
- Do not silently retry or hand-edit `current` or release records.
- Read the release status and reconcile before any retry. Never repeat a release whose outcome is unknown.
- Report the exact failure, receipt status, and logs to Jim.
- After a tooling defect, add and run a regression test before the next attempt. A mistyped input needs only the corrected value; real tool or artifact drift needs fresh approval.
- For controller apps, roll back via `Deploy.ps1 -Action Rollback` with the saved plan/approval, or re-release the previous known-good commit SHA via `Deploy.ps1 -Action Release -Commit <previous-sha>`.
- For hand-placed, Fit Track, directory, or file-set apps, re-release the previous known-good commit SHA via `Deploy.ps1 -Action Release -Commit <previous-sha>`.

## Phase 6: Post-deploy cleanup (Automatic)

Once production verification passes, clean up automatically without waiting to be asked:

1. **Close linked GitHub issues:**
   ```powershell
   gh issue close <number> --repo purduepete/<repo> --comment "Deployed commit <7-char-sha> to jimbrownhome1 at <local-time>. Verified via localUrl, Cloudflare Access gate, and Solution Directory /deployments.json."
   ```
2. **Stop local previews:**
   - Run `Manage-Preview.ps1 -Action Stop -App <app> -Session <session-id>`.
   - Verify the process exited and the port is free. Close temporary browser pages if open.
3. **Branch and worktree hygiene:**
   - If a temporary branch or worktree was used, merge to `main`, push `main`, and remove the finished branch/worktree.

## Phase 7: Audits, cross-repo hygiene, and continuous improvement (Scenarios 8, 9, 10)

### Web consistency and responsiveness audits (Scenario 9)

Run from `C:\Files\Dev\main\solution-deploy`:

- All managed apps (Tailscale): `npm run check:web` (or `node scripts/Test-WebStandard.mjs --app <id>`)
- Public Cloudflare Access check: `npm run check:web:public`
- Pair automated results with `web-design` checks:
  - Both dark and light themes, first-load 600ms fade, zero native `<select>`/`<datalist>`.
  - Desktop, tablet, and phone viewports with CDP `pointer: coarse` touch emulation.
  - Control height consistency, label/value baseline alignment, and `320px` wrapping.
- Exclude `ride-and-lift` and `pgweb`.
- If Jim wants recurring checks, offer to schedule a weekly audit via `configureAutomation`.

### Cross-repo hygiene sweep (Scenario 10)

When Jim asks for a hygiene check or "what else needs attention":

1. Read managed repos from `environments\releases.json` (skip `ride-and-lift` and `pgweb`). If Jim asks about all repos or folders, also inspect each immediate folder under `C:\Files\Dev\main`; report non-repos and inaccessible folders separately.
2. Check each repo for:
   - Unmerged branches or extra worktrees (`git worktree list`, `git branch -vv`).
   - Uncommitted local changes (`git status -s`).
   - Open GitHub issues (`gh issue list --state open`).
   - Whether its checked-out commit matches its current upstream via `git ls-remote`; report missing upstreams, unavailable remotes, and differing commits rather than assuming cached tracking refs are current.
3. Inspect sibling `*.worktrees` folders separately, including hidden contents. Identify registered worktrees and ownership before proposing cleanup. Remove only explicitly approved, verified empty folders non-recursively; never discard unmerged or active work.
4. If a GitHub lookup fails and an inherited token is in use, retry the read-only lookup in a child process without `GH_TOKEN` and `GITHUB_TOKEN` so `gh` can use its stored login. Do not print credentials or change them globally; report any remaining failure.
5. Check `Manage-Preview.ps1 -Action Status` for stale or orphaned previews.
6. Report a single prioritized action list.

### Continuous workflow improvement / retro (Scenario 8)

After a deploy or audit where friction occurred (manual workaround, missed check, confusing flag, repeated UI feedback):

1. Add a 2-3 bullet **Workflow retro** section to the completion report identifying what slowed the run down and the exact rule or script change to fix it.
2. When Jim approves (or immediately when he says "learn!" / "update the workflow"), update the right source of truth:
   - Workflow steps: `C:\Files\Dev\main\copilot\skills\solution-dev\SKILL.md` and `C:\Files\Dev\main\solution-deploy\docs\DevelopmentWorkflow.md`
   - UI standards: `C:\Files\Dev\main\copilot\skills\web-design\SKILL.md`
   - Global preferences: `C:\Files\Dev\main\copilot\global-instructions\personal.instructions.md`
   - Release procedures: `C:\Files\Dev\main\solution-deploy\docs\ReleaseCommands.md`
