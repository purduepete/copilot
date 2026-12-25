# Database migrations and release pre-flight

Reference for `solution-dev` Phase 1, Phase 4, and `DevelopmentWorkflow.md`
section 4. The general steps apply to every database-backed solution in
`C:\Files\Dev\main\solution-deploy\environments\releases.json`. Solution-specific
routes, identities, and evidence are in the route table.

`ride-and-lift` and `pgweb` stay excluded from automated releases. M2a, M2b,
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

| Step              | Rule                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| ----------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| M0 Route          | Name the route, runner, identity, evidence, recovery, and approver from the table. Unsupported means stop at Checkpoint 1.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| M1 Compatibility  | State each direction separately: old code on the new schema, and new code on the old schema. Cite the runtime schema check. Additive DDL is not compatible when the ledger version changes. The answers set the order (migrate first, or stop the app) and the recovery plan.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| M2a Offline check | Seconds, no host. Run `scripts\Test-ReleasePreflight.ps1 -App <app> -Offline` from solution-deploy. It resolves `-Commit` (default `HEAD`) with `git rev-parse` and checks a pushed, clean tree; package closure (every file a file-set script loads through `$PSScriptRoot` ships beside it); function wiring (no shipped function without a call site; an export is not a call); and market hours. Wiring catches only a function with zero call sites. A check called on one path but missing on another still needs the plan review. SQL location rules are checked in M2b, because they need the deployed commit.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| M2b Host check    | Same script without `-Offline`: one read-only SSH call. Reads the release record, diffs deployed to target commit, and reports the database route: `Routine`, or `LedgerMigration` (passes; Ship applies the files first). `ReviewedMigration` now appears only for SQL outside an app's migrations directory or a manifest change Ship cannot prove. It also warns when the host's installed framework differs from the local solution-deploy checkout (host-side release steps run the installed copy). Advisory only: the release repeats the checks under its lock. |
| M3 Review         | Independent review of the exact SQL, procedure, and recovery. Approval is bound to the reviewed file hashes, host, and action. Any change to reviewed bytes invalidates M3. |
| M5 Backup         | Ledger route: Ship takes a `pg_dump` of the database before applying anything (`apps\<app>\shared\backups\pre-migrate-<id>.dump`, with a receipt) and stops if the dump fails. For a live data write outside a migration, take and record a backup first. |
| M6 Apply          | Ledger route: `Ship.ps1` applies pending files in order, each in a transaction with its ledger row, before the release. Destructive statements stop it until `-AllowDestructive` (after M3 and Jim's yes). A live data write outside a migration runs only the reviewed statements. Never ad hoc. |
| M7 Verify         | Live state first (ledger rows, schema version, the data checks named in the plan). Ship's summary line covers readiness, the Cloudflare Access redirect and the Solution Directory record. |
| M8 Recover        | Read status and reconcile before any retry. Never repeat an unknown outcome. Use the decision table below. After a tooling defect, add and run a regression test before the next attempt. A mistyped input needs only the corrected value. Real tool or artifact drift needs fresh approval and requalification. |

### Recovery decision table (fill in before M6)

| Phase reached                   | Default action                                    | Needs Jim                                            |
| ------------------------------- | ------------------------------------------------- | ---------------------------------------------------- |
| Before migration commit         | Route recovery rolls back and resumes the old app | No, if the route reports a verified rollback         |
| After commit, before activation | Finish activation of the new release              | No, if activation inputs are unchanged               |
| After production writes resume  | Fix forward                                       | Yes. A restore discards writes made after the backup |
| Unknown outcome                 | Read status only; do not retry                    | Yes                                                  |

## Readiness and authorization

1. Report "ready to release" only when M2a and M2b pass for the exact commit and
   installed tooling and applicable approvals are in place. Report component results as "components pass".
2. Continue without asking while the next step is inside the approved plan and
   reviewed hashes. Stop when: reviewed SQL or tooling changed; an approval expired;
   a new outage window is needed; an outcome is unknown; a gate rejects for a reason
   not in the plan; or verification fails.

## Ledger route (Ship.ps1)

For `career-manager`, `work-log`, `web-inventory`, `web-options` and `web-portfolio` (`"migrations":
"ledger"` in `releases.json`). `Ship.ps1` applies new migration files from the app's migrations directory before
the release (`Invoke-AppMigrations`, `AppProvisioning.psm1`): backup first, recorded in the app's migration ledger.
It stops, before applying anything, on:

- a destructive statement (rerun with `-AllowDestructive` only after M3 review of that file);
- a file that changed after it was applied;
- a file that creates a table but grants the runtime role nothing (the app's migrations own its runtime grants).

Additive changes still follow widen-first: release `SCHEMA_VERSION_MAX` raised to the target first when the old
release must keep running against the new schema, then the migration, then raise `SCHEMA_VERSION_MIN` later.

To move another existing database app onto this route, run `scripts\Initialize-MigrationLedger.ps1 -App <app>` once (it records applied files only with evidence: a matching `appliedDatabaseInputs` digest at app or job level, `-AssumeApplied` for a file whose tables all exist, or `-CheckedByHand` for a file that creates no table and whose effects you checked live), then set `"migrations": "ledger"`. Ship refuses to run migrations against a database that has tables but no ledger.
Destructive or breaking changes need M3 review of the exact SQL before `-AllowDestructive`.

The protected controller route (saved plans, the SYSTEM executor) was retired on 12/20/2026 (solution-deploy 081e0ba).
## Route table

Applies to all apps in `releases.json`. Verify each row at M0; the code is the
source of truth.

| App             | Procedure          | Database                                 | Route for a schema change                                                                                                                                                                                                                | Identity                                                        | Evidence                                                                                                                | Recovery                                                   |
| --------------- | ------------------ | ---------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------- |
| ferry-tracker   | VPS (vps/ toolkit) | SQLite on headlonglabs-vps, `user_version` 4 | **VPS route**: add the next migration to `server/src/db/schema.ts`; the app applies it at startup. Rehearse on a copy of the latest jimbrownhome backup (`.db.gz`), then `bootstrap.sh release` (build `better-sqlite3` on the VPS). Ship and Deploy refuse VPS apps. PostgreSQL `ferry_tracker` was retired 12/25/2026. | service user on the VPS | `PRAGMA user_version` and `schema_migrations` | Restore the previous jimbrownhome backup copy |
| home-automation | hand-placed        | SQLite on jimbrownhome1 (`shared\data\home-automation.sqlite3`), `user_version` 1 | **App-owned**: raise `SCHEMA_VERSION` in `sqlite_storage.py` and add the upgrade step there (none exists yet; startup refuses a version mismatch). Rehearse on a copy from the latest nightly backup, then Ship. PostgreSQL `home_automation` was retired 12/25/2026. | `sd-home` | `PRAGMA user_version` | Restore the nightly copy (`docs\PostgreSQLBackups.md`); schedules then need **Confirm clock recovery** |
| team-scoreboard | VPS (vps/ toolkit) | SQLite on headlonglabs-vps, schema 1      | **VPS route**: add the next file under `deploy\sqlite`, apply it to a copy with the app's `deploy/sqlite-tool.mjs`, restore with `bootstrap.sh restore-db` (READ_ONLY first). Ship and Deploy refuse VPS apps. PostgreSQL `team_scoreboard` was retired 12/24/2026. | service user on the VPS | `solutiondeploy_schema` row | Restore the previous jimbrownhome backup copy |
| the-workbench   | VPS (vps/ toolkit) | SQLite on headlonglabs-vps, schema 13     | **VPS route**: add the next file under `deploy\sqlite`, apply it to a copy with the app's `deploy/sqlite-tool.mjs`, restore with `bootstrap.sh restore-db` (READ_ONLY first). Ship and Deploy refuse VPS apps. PostgreSQL `the_workbench` was retired 12/24/2026. | service user on the VPS | `solutiondeploy_schema` row | Restore the previous jimbrownhome backup copy |
| fit-track       | VPS (vps/ toolkit) | SQLite on headlonglabs-vps, schema 1      | **VPS route**: add the next numbered file under `deploy\sqlite`, rehearse it on a copy of the latest jimbrownhome backup (`.db.gz`), stop the app, apply it, then `bootstrap.sh release` (it installs the Python packages). Ship and Deploy refuse VPS apps. PostgreSQL `fit_track` was retired 12/25/2026. | service user on the VPS | `solutiondeploy_schema` row | Restore the previous jimbrownhome backup copy |
| work-log        | hand-placed        | PostgreSQL `work_log`                    | **Ledger route** (Ship applies the migration files; see above). Roles predate the convention, so `releases.json` declares them in a `database` block. | `work_log_{owner,runtime}`                                      | ledger                                                                                                                  | Re-release previous SHA; restore the pre-migrate dump      |
| web-bookmarks   | VPS (vps/ toolkit) | SQLite on headlonglabs-vps, schema 1      | **VPS route**: add the next file under `deploy\sqlite`, apply it to a copy with the app's `deploy/sqlite-tool.mjs`, restore with `bootstrap.sh restore-db` (READ_ONLY first). Ship and Deploy refuse VPS apps. PostgreSQL `web_bookmarks` was retired 12/24/2026. | service user on the VPS | `solutiondeploy_schema` row | Restore the previous jimbrownhome backup copy |
| web-inventory   | hand-placed        | PostgreSQL `web_inventory`               | **Ledger route** (Ship applies the migration files; see above). Roles declared in the `releases.json` `database` block. `sql\` holds the retired Azure SQL scripts; only `deploy\postgresql` counts. | `web_inventory_{owner,runtime}`                                 | ledger                                                                                                                  | Re-release previous SHA; restore the pre-migrate dump      |
| web-options     | hand-placed        | PostgreSQL `web_options` and Azure SQL   | PostgreSQL: **Ledger route** (Ship applies `database\postgres`; see above). Azure SQL: **unsupported** in solution-deploy. Market-hours gate applies. | `sd_web_options_{owner,migrator,runtime,reader}`                | ledger                                                                                                                  | Re-release previous SHA; restore the pre-migrate dump      |
| web-portfolio   | hand-placed        | Azure SQL and stock-collector PostgreSQL | PostgreSQL `web_portfolio`: **Ledger route** (Ship applies `stock-collector\database\postgres`; the job gate maps the ledger into its release folder). Azure SQL: **unsupported**. Market-hours gate applies. | `sd_web_portfolio_{owner,migrator,runtime,api_reader,telegram_writer}` | ledger                                                                                                         | Re-release previous SHA; restore the pre-migrate dump      |
| plex            | hand-placed        | None                                     | M0 only                                                                                                                                                                                                                                  | n/a                                                             | n/a                                                                                                                     | n/a                                                        |
| blank-page      | shared (directory) | None                                     | M0 only                                                                                                                                                                                                                                  | n/a                                                             | n/a                                                                                                                     | n/a                                                        |
| solution-deploy | shared             | None of its own; hosts `postgres-backup` | Tooling, not schema. A change to the backup or a release runner makes the next migration on that route need the Full test tier. | n/a | Package closure, tool hashes | Re-release previous SHA |
| ride-and-lift   | manual (excluded)  | JSON files                               | Manual. M0 plus a file copy before the edit                                                                                                                                                                                              | n/a                                                             | n/a                                                                                                                     | Restore the copied file                                    |
| pgweb           | manual (excluded)  | None (client)                            | Manual binary update. SQL run through it follows the destination database's row                                                                                                                                                          | n/a                                                             | n/a                                                                                                                     | n/a                                                        |

The fast lane (expand-only migration without a fence) is withheld until a route is
qualified end to end for it: runtime and fingerprint accept the change, and the
route and recovery procedure are reviewed.

## Test tiers (solution-deploy)

| Tier       | Contents                                                                                                              | Runtime                        | When                                                                               |
| ---------- | --------------------------------------------------------------------------------------------------------------------- | ------------------------------ | ---------------------------------------------------------------------------------- |
| Pre-flight | `scripts\Test-ReleasePreflight.ps1 -App <app>` (M2a and M2b)                                                          | 3 to 9 seconds                 | Before every production release, including UI-only                                 |
| Core       | `scripts\Invoke-SolutionDeployTests.ps1 -Tier Core`: every `Describe` not tagged `Slow` (781 tests)                   | About 70 seconds               | Every solution-deploy commit                                                       |
| Full       | `scripts\Invoke-SolutionDeployTests.ps1 -Tier Full` | About 3 minutes | Before `Update-Host.ps1`, a solution-deploy tooling release, or a database release |

App repos keep their own unit, lint, build, and browser/e2e rules.

## Review package and runbook template

Give reviewers and the release run one file with these sections:

1. Change, commit SHA (40 characters), and app row from the route table.
2. M1 compatibility, both directions, with the cited runtime check.
3. Exact SQL with SHA-256 hashes, and tooling hashes.
4. M2a and M2b output.
5. Backup location, restore check, and off-host check (filled at M5).
6. Exact `Ship.ps1` command (and `-AllowDestructive` only if approved).
7. Recovery decision table.
8. Verification checks and expected values.
