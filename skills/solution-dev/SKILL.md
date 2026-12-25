---
name: solution-dev
description: >-
  End-to-end development, review, local preview, auditing, and production
  deployment workflow for apps managed by solution-deploy. Acts as @jimb's
  deployment engineer to minimize manual steps across GitHub issues, multi-model
  plan verification, adversarial review, local preview iteration, database and
  market-hours gates, one-command Ship.ps1 releases, verification, cleanup, web-standard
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
2. Look at the local preview and give feedback until it is right.
3. Say "ship it".

Jim does not want to make deployment decisions. Never ask him about consent flags, components, release routes,
market hours, approval hashes, rehearsals, reviews of routine SQL or verification details: `Ship.ps1` and
`New-App.ps1` decide those. Ask only when a choice changes what he gets (scope, data loss, a secret only he has).

Always exclude `ride-and-lift` and `pgweb` from issue scans, audits, hygiene checks, and automated releases.

## Guidance mode (`guidance`)

When the user invokes this skill with `guidance` (for example `/solution-dev guidance`, `solution-dev guidance`, or `workflow guidance`), do **not** run commands or edit files. Reply immediately with this quick-reference menu:

- **Find open issues:** `check open issues` or `check open issues in fit-track`
- **Start from a description:** `start work on home-automation: <what you want>`
- **Force a full multi-model + adversarial plan:** `develop a plan for <app> #<issue>` (runs 2 other model families + adversarial review, pauses at Checkpoint 1)
- **Quick UI/copy change (Light tier):** `iterate on <app>: <small tweak>` (skips heavy plan review, goes straight to local preview at Checkpoint 2)
- **Start or reopen local preview:** `start local preview for <app>`
- **Deploy after preview sign-off:** `ship it` (one `Ship.ps1` run: commit, push, tests, pre-flight, migrations, release, verification, automatic rollback, closes the issue, stops preview)
- **Install a new app:** `install <app>` (one `scripts\New-App.ps1` run after the inventory entries are added)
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
- **Release route:** nothing to decide for code-only changes or for ledger apps (`"migrations": "ledger"`), where Ship applies additive migrations. Every PostgreSQL app is a ledger app; only Azure SQL changes (Web Options/Portfolio) are unsupported. For Fit Track, raise `database.schemaVersion` in `deploy\application.json` in the same commit as its migration.

## Phase 2: Tiered planning, multi-model verification, and adversarial review (Scenarios 4 & 5)

Choose the review tier based on change risk:

| Tier | Applies to | Review required | Pause for Jim? |
| --- | --- | --- | --- |
| **Light** (default) | Everything not listed under Full, including features, multi-file logic and additive SQL migrations | Short inline plan | No; state the plan and proceed to preview |
| **Full** | Only when Jim asks ("develop a plan"), or for destructive SQL (`DROP`, `TRUNCATE`, `DELETE FROM`), auth/Cloudflare Access changes | **2 other model families** + **adversarial review** | **Yes (Checkpoint 1)** |

### Running a Full-tier plan review

1. Write a grounded plan citing exact files, line numbers, affected components, DB/migration impact, and rollback path. For a schema change, include the M0 route row, the M1 compatibility answer in both directions, and the recovery decision table, using the review package template in [database-migrations.md](database-migrations.md).
2. **2-model-family verification (Scenario 4):** launch 2 read-only subagent reviews using 2 different model families from your primary model (for example, Claude + Gemini + GPT). Give each the complete plan and key file paths. Ask each for a concise verdict (Approve / Approve with changes / Block) and concrete findings.
3. **Adversarial review (Scenario 5):** run `rubber-duck` (or a third independent review pass) specifically tasked with breaking the plan:
   - Edge cases, race conditions, and partial failure states.
   - Migration safety: destructive statements, widen-first order (M1), and the runtime `GRANT` in any file that creates a table.
   - Market-hours windows, collector collisions, or release lock conflicts.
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

## Phase 4: Ship (Scenario 7)

When Jim says "ship it" or "commit, push and deploy", run one command from a PowerShell (`pwsh`) tool, never Git Bash:

```powershell
C:\Files\Dev\main\solution-deploy\Ship.ps1 <app> -Message '<commit subject>' [-Issue <n>] [-Component <name>]
```

- Write the commit message yourself (with the required trailer in the body if you commit first; `-Message` commits everything that is uncommitted). If the repo has unrelated uncommitted work of Jim's, commit only your files yourself and omit `-Message`; Ship refuses a dirty tree rather than shipping it.
- **Commit only this session's files.** Sessions share one checkout, so run `git status -s` right before committing and stage your own files by path. When it lists a file you didn't edit, don't use `git add -A`, `git commit -a` or `-Message` (it stages everything): commit your paths yourself, leave the rest alone and tell Jim if it blocks Ship. If your own edits disappear from the status, check `git log -3 --stat` before redoing them; another session may have committed them.
- Ship runs the fast tests, waits for the market close for Web Options, Web Portfolio and the finance launcher (do not ask; pass `-Now` only if Jim said to release during market hours), runs the read-only pre-flight, applies new migration files for `"migrations": "ledger"` apps after a backup, runs `Deploy.ps1 -Action Release` with the routine consent flags, verifies readiness, the Cloudflare Access redirect and the Solution Directory record, rolls a release-folder app back automatically when the new release fails after the switch, removes old release folders (keeps current, the two before it and anything still in use), closes `-Issue` and sends Pushover on failure or long runs.
- `solution-deploy` needs `-Component`. `web-bookmarks` tampermonkey still uses `.\tampermonkey\Publish.ps1 -Commit <sha>`.
- A destructive migration stops Ship. That is a Full-tier change: get Jim's yes, then rerun with `-AllowDestructive`.
- A changed SQL file that was already applied still stops the release: add a new migration file instead. Azure SQL changes stay unsupported (see [database-migrations.md](database-migrations.md)).
- Never run 2 releases at once. Never bypass `Deploy.ps1` with direct copies, task restarts or hand-edited records.
- **Re-ship sweeps use HEAD, never the recorded commit.** To check apps without a code change, run `Ship.ps1 <app>` (it ships the pushed HEAD and returns `NoChanges` when production already matches). Never pass `-Commit` with the commit from a release record or the Solution Directory: files on the host may have been changed by hand since that record (the HeadlongLabs rename did this), so the old commit puts old files back (postgres-backup on 12/19/2026) or trips the manifest gate (the Fit Track upload watcher). Use `-Commit <older sha>` only for an intended rollback to a known-good commit.

### New apps

Add the `releases.json` entry (copy `career-manager`), the `sites.json` card, the Release commands row and the first-load probe target; run `npm test`; commit and push solution-deploy. Then run `C:\Files\Dev\main\solution-deploy\scripts\New-App.ps1 -App <id>`. It can be rerun and continues where it stopped. If it stops for `requiredSecrets`, give Jim the printed `Set-AppSecret.ps1` lines (they need a normal PowerShell window) and rerun after he says done.

## Phase 5: Report or recover

- Ship prints one summary line; report it with the release time in Jim's local time zone. No separate verification pass is needed when Ship succeeds.
- If Ship fails before the switch, production is unchanged: fix the cause and ship again.
- If Ship rolled back, report the cause from its message, fix it, and ship again. Do not retry a release whose outcome is unknown (`Outcome unknown` in the error): read `state\common-release.json` and the operation folder on the host first.
- No app uses the slow controller path any more (retired 12/20/2026). Every PostgreSQL app is a ledger app whose migrations own the runtime grants (`"runtimeGrants": "migrations"`): a migration that creates a table must also `GRANT` it to the app's runtime role (named in its `releases.json` `database` block or `sd_<app>_runtime`), or Ship stops before applying it.
- For Home Automation, ignore expected discovery errors for `Living Room Standing`, `Family Room standing`, and `Back Yard` lights.
- Home Automation reports `Weather readings are missing, stale, or unavailable` for up to about 2 minutes after a restart. Wait 2 minutes before checking its automation status, and investigate only if the message stays.
## Phase 6: Post-deploy cleanup (Automatic)

Once production verification passes, clean up automatically without waiting to be asked:

1. **Close linked GitHub issues:** pass `-Issue <n>` to Ship; it closes them after a successful release.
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
