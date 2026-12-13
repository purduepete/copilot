# Database migrations and release pre-flight

Reference for `solution-dev` Phase 1, Phase 4, and `DevelopmentWorkflow.md`
section 4. The general steps apply to every database-backed solution in
`C:\Files\Dev\main\solution-deploy\environments\releases.json`. Solution-specific
routes, identities, and evidence are in the route table.

`ride-and-lift` and `pgweb` stay excluded from automated releases. M2a, M2b, M4,
and M6 do not apply to them. M0 and the standing review rule still apply: a manual
SQL run through pgweb inherits the destination database's M0 to M8 rules, and a
ride-and-lift data-file change needs a copy of the JSON file before the edit.

## Classify at intake (M0)

Classify every change before the plan is written:

1. **No database change.** Skip M1 to M8. Run M2a and M2b before release.
2. **Schema change:** any changed `*.sql`, `deploy\postgresql\*`,
   `database.schemaVersion`, or role or grant change. Full tier. Run M0 to M8.
3. **Live data write** outside a migration file. Full tier. Independent review of the
   exact statements before running (standing rule). Run M5 to M8.

For a schema change, copy the solution's row from the route table into the plan:
route, runner, identity, evidence, recovery, approver. If the row says
**unsupported**, or the change removes an applied SQL file, stop at Checkpoint 1
and scope the missing route as separate tooling work with its own estimate.

## Standard procedure (M0 to M8)

| Step | Rule |
| --- | --- |
| M0 Route | Name the route, runner, identity, evidence, recovery, and approver from the table. Unsupported means stop at Checkpoint 1. |
| M1 Compatibility | State each direction separately: old code on the new schema, and new code on the old schema. Cite the runtime schema check. Additive DDL is not compatible when the ledger version or the controller fingerprint changes. The answers set the order (migrate first, or stop the app) and the recovery plan. |
| M2a Offline check | Seconds, no host. Run `scripts\Test-ReleasePreflight.ps1 -App <app> -Offline` from solution-deploy. It resolves `-Commit` (default `HEAD`) with `git rev-parse` and checks a pushed, clean tree; package closure (every file a file-set script loads through `$PSScriptRoot` ships beside it); function wiring (no shipped function without a call site; an export is not a call); and market hours. Wiring catches only a function with zero call sites. A check called on one path but missing on another still needs the plan review. SQL location rules are checked in M2b, because they need the deployed commit. |
| M2b Host check | Same script without `-Offline`: one read-only SSH call. Reads the release record, diffs deployed to target commit, and reports the route Release will accept (`Routine`, `ApprovedManifest` with the manifest SHA-256, or `ReviewedMigration` with the changed inputs, applying `appliedDatabaseInputs` digests). For controller apps it also reports executor idle, lock, pending result, task time limit, and installed executor drift from the local solution-deploy checkout. The task time limit must cover backup plus migration plus activation. Advisory only: `Deploy.ps1` repeats the mutable checks under its lock, and host-local maintenance must not run during the release. Tool hashes (`psql`, runtime) are checked by `Deploy.ps1` before downtime. |
| M3 Review | Independent review of the exact SQL, procedure, and recovery. Approval is bound to the reviewed file hashes, host, and action. Any change to reviewed bytes invalidates M3 and the affected M4 evidence. |
| M4 Rehearsal | One command on a disposable copy, using the real runner and backup scripts: interrupt before and after commit, recover, retry. Rerun the interrupt and recovery cases for each new migration. Reuse earlier tooling evidence only when tooling hashes are unchanged and the new SQL runs in one transaction with no nontransactional statements. The rehearsal runs on the controller against a disposable PostgreSQL container and calls the same Windows scripts, executor callbacks, and package file list the host installs. Host-only behavior (scheduled-task identity, host ACLs) is verified by M2b before the release and by M7 after it. |
| M5 Backup | Taken by the route after writes stop. Restore verified. Off-host copy verified. Record the location before M6. No nightly-backup shortcut. |
| M6 Apply | Only through the route's runner via `Deploy.ps1` or the reviewed tool, with passing M3 and M4 evidence and M2b from the same session. Never ad hoc. |
| M7 Verify | Live state first (ledger version, the data checks named in the plan). For digest routes, record digests next, rerun eligibility, then release. Finish with all 5 checks in `DevelopmentWorkflow.md` section 5. |
| M8 Recover | Read status and reconcile before any retry. Never repeat an unknown outcome. Use the decision table below. After a tooling defect, add a regression test and rerun M4 before the next attempt. A mistyped input needs only the corrected value. Real tool or artifact drift needs fresh approval and requalification. |

### Recovery decision table (fill in before M6)

| Phase reached | Default action | Needs Jim |
| --- | --- | --- |
| Before migration commit | Route recovery rolls back and resumes the old app | No, if the route reports a verified rollback |
| After commit, before activation | Finish activation of the new release | No, if activation inputs are unchanged |
| After production writes resume | Fix forward | Yes. A restore discards writes made after the backup |
| Unknown outcome | Read status only; do not retry | Yes |

## Readiness and authorization

1. Report "ready to release" only when M2a, M2b, and M4 pass for the exact commit and
   installed tooling. Report component results as "components pass".
2. Continue without asking while the next step is inside the approved plan and
   reviewed hashes. Stop when: reviewed SQL or tooling changed; an approval expired;
   a new outage window is needed; an outcome is unknown; a gate rejects for a reason
   not in the plan; or verification fails.

## Route table

Applies to all apps in `releases.json`. Verify each row at M0; the code is the
source of truth.

| App | Procedure | Database | Route for a schema change | Identity | Evidence | Recovery |
| --- | --- | --- | --- | --- | --- | --- |
| ferry-tracker | controller | PostgreSQL `ferry_tracker`, schema 2 | **Unsupported.** Routine release rejects changed migrations (`RoutineRelease.psm1:203`). Exact-version runtime check (`server\src\db\postgres.ts:101`). | `sd_ferry_tracker_{owner,migrator,runtime}` | `solutiondeploy_schema` ledger, fingerprint | Controller `Recover`, `Rollback` |
| home-automation | controller | PostgreSQL `home_automation`, schema 1 | **Unsupported** (same gate) | `sd_home_automation_*` | ledger, fingerprint | Controller `Recover`, `Rollback` |
| site-dock | controller | PostgreSQL `site_dock`, schema 1 | **Unsupported** (same gate) | `sd_site_dock_*` | ledger, fingerprint | Controller `Recover`, `Rollback` |
| team-scoreboard | controller | PostgreSQL `team_scoreboard`, schema 1 | **Unsupported** (same gate) | `sd_team_scoreboard_*` | ledger, fingerprint | Controller `Recover`, `Rollback` |
| the-workbench | controller | PostgreSQL `the_workbench`, schema 12 | **Unsupported after 12.** The fenced path is hard-coded to 11 to 12 (`Release.psm1:105-116`, `RoutineRelease.psm1:58`). | `sd_the_workbench_*` | ledger, fence record, backup evidence | Controller `Recover` with the saved plan |
| fit-track | fit-track | PostgreSQL `fit_track`, schema 4 | Reviewed `psql` as `postgres`, `SET ROLE sd_fittrack_owner`; SQL only in `deploy\postgresql` (`FitTrackRelease.psm1:37`) | Legacy names `sd_fittrack_*` (not the generic `sd_fit_track_*`) | `Get-FitTrackSourceDigest` for SQL and `deploy\application.json` in `appliedDatabaseInputs` (`FitTrackRelease.psm1:32`) | Re-release previous SHA; schema recovery per reviewed plan |
| work-log | hand-placed | PostgreSQL | Stopped migration (`HandPlacedRelease.psm1:411`, `ReleaseCommands.md:88-104`); the company runner is one-time | per `ReleaseCommands.md` | Normalized digest in `appliedDatabaseInputs` (`HandPlacedRelease.psm1:118-130`) | Operator recovery per `ReleaseCommands.md` |
| web-bookmarks | hand-placed | PostgreSQL `web_bookmarks` | Reviewed SQL apply, then digest | Verify at M0 | Normalized digest | Re-release previous SHA |
| web-inventory | hand-placed | PostgreSQL | Reviewed SQL apply, then digest | Verify at M0 | Normalized digest | Re-release previous SHA |
| web-options | hand-placed | PostgreSQL collector and Azure SQL | PostgreSQL: reviewed apply, then digest. Azure SQL: **unsupported** in solution-deploy | Verify at M0 | Normalized digest | Re-release previous SHA |
| web-portfolio | hand-placed | Azure SQL and stock-collector PostgreSQL | Same as web-options. Market-hours gate applies. | Verify at M0 | Normalized digest | Re-release previous SHA |
| plex | hand-placed | None | M0 only | n/a | n/a | n/a |
| blank-page | shared (directory) | None | M0 only | n/a | n/a | n/a |
| solution-deploy | shared | None of its own; hosts `postgres-backup` | Tooling, not schema. A change to the executor, backup, or runner makes the next migration on that route need the Full test tier and a fresh M4 rehearsal. | n/a | Package closure, tool hashes | Re-release previous SHA |
| ride-and-lift | manual (excluded) | JSON files | Manual. M0 plus a file copy before the edit | n/a | n/a | Restore the copied file |
| pgweb | manual (excluded) | None (client) | Manual binary update. SQL run through it follows the destination database's row | n/a | n/a | n/a |

The fast lane (expand-only migration without a fence) is withheld until a route is
qualified end to end for it: runtime and fingerprint accept the change, recovery is
rehearsed, and the route is reviewed.

## Test tiers (solution-deploy)

| Tier | Contents | Runtime | When |
| --- | --- | --- | --- |
| Pre-flight | `scripts\Test-ReleasePreflight.ps1 -App <app>` (M2a and M2b) | 3 to 9 seconds | Before every production release, including UI-only |
| Core | Full test file for every modified module, plus all `Describe` blocks not tagged `Slow` | About 75 seconds | Every solution-deploy commit |
| Full | Whole Pester suite plus the M4 rehearsal | About 3 minutes plus rehearsal | Before a release that changes solution-deploy tooling or a database |

App repos keep their own unit, lint, build, and browser/e2e rules.

## Review package and runbook template

Give reviewers and the release run one file with these sections:

1. Change, commit SHA (40 characters), and app row from the route table.
2. M1 compatibility, both directions, with the cited runtime check.
3. Exact SQL with SHA-256 hashes, and tooling hashes.
4. M2a and M2b output.
5. M4 rehearsal receipt: commit, tooling hashes, cases run, result.
6. Backup location, restore check, and off-host check (filled at M5).
7. Exact `Deploy.ps1` command and approval flags.
8. Recovery decision table.
9. Verification checks and expected values.
