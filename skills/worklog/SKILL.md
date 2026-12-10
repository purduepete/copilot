---
name: worklog
description: >-
  Track time with the cloud-hosted WorkLog CLI (wl.ps1), never Outlook. Start, stop,
  switch, back-fill, edit, duplicate, or delete tasks; resolve "item N" as today's Nth
  entry; word titles and accomplishments; open, recap, and close the work day; manage
  profiles and time bounds; link GitHub issues as task notes; mine VS Code, Copilot
  sessions, and the calendar into entries; keep date-bound notes. WHEN: start work,
  stop work, switch task, log time, add a task, I worked on X, since my last item,
  edit item N, delete item N, duplicate item N, shorten the title, add accomplishments,
  lunch, commute, find gaps, start of day, clock in, end of day, wrap up my day,
  highlights, recap my day, set profile, get profile, list profiles, time bound on or
  off, link GitHub issue to item N, get session tasks, get vscode tasks, get calendar
  tasks, what am I working on, jot a note, remember this, dashboard, standup, weekly
  summary.
argument-hint: Describe the task plus any time/category/project (e.g. "log lunch 12:00-12:30", "end my day", "set profile home")
---

# WorkLog

Personal time tracking via a **cloud-hosted** PowerShell CLI (Azure Functions + SQL).
**Always use this for time-tracking requests — never Outlook.** All commands run through
one entry point, which calls the hosted API (auth via `az` token, no secret):

```
pwsh -File C:\Files\Dev\main\work-log\cli\wl.ps1 <command> [args]
```

Profiles keep logs separate: `work` and `home`. Each machine has a **default
profile** — **don't assume `work`**: read it first with
`pwsh -File C:\Files\Dev\main\work-log\cli\wl.ps1 profile` (prints `Current profile: <name>`)
and use that as the active profile, overriding with `-Profile <name>` only when the user
asks for the other log. Everything persists to PostgreSQL on jimbrownhome1 and is
visible on the web dashboard (https://work-log.headlonglabs.com/app).

## Load on demand

Read the matching reference before acting on these requests:

| Request | Read |
|---|---|
| Start of day, highlights or day recap, end of day | `references/day.md` |
| Show, set, list, create, rename, or delete a profile; time bound on/off | `references/profile.md` |
| Link a GitHub issue or PR to an item; close the issue with the task | `references/github.md` |

## Commands

| Command | Purpose | Key args |
|---|---|---|
| `start "<title>"` | Begin a new running task | `-Category -Project -Ado -Tags -At <when> -AfterLast` |
| `startday` / `endday` | Mark the start/end of the work day (**0-minute marker** task) | `-At <when>` |
| `stop "<accomplishment>"` | Close the open task | `-Id -Blocker -Status <done\|in-progress> -At <when>` |
| `switch -Id <n>` | Switch active task to id n | |
| `add "<title>"` | Back-fill a **completed** task | `-Start <when> -End <when> -Category -Project -Ado -Tags -Accomplishment` |
| `edit -Id <n>` | Modify an entry | `-Title -Category -Project -Ado -Start -End -Accomplishment -Blocker -Status -Reopen` |
| `tasknote "<text>"` | Add a note to the open (or `-Id`) **task/session** | `-Id` |
| `note "<text>"` | Add a standalone **date-bound note** (not time-bound) | `-Date -Category -Tags` |
| `note -Id <n> ...` | Edit note n (`-Text -Date -Category -Tags`) or delete it (`-Remove`) | |
| `notes` | Rebuild + open the notes dashboard, then list recent notes | `-Days -NoOpen` |
| `close "<accomplishment>"` | Stop + optionally close a GitHub issue | `-Id -Issue -RepoPath -Commit -CloseIssue` |
| `summary "<text>"` | Set the day's commentary | |
| `status` | Show open sessions + time logged today | |
| `log -Days <n>` | List recent entries (ids, start, minutes, title) | |
| `delete -Id <n>` | Delete a session (`-Id` is the **actual global id**) | |
| `search "<q>"` | Search all sessions | `-Days <n>` |
| `standup` / `week` / `dashboard` | Regenerate the respective HTML report | `-NoOpen` |
| `serve` | Print the hosted dashboard URL (no local server — fully web) | |
| `profile [name]` | Show or set this machine's default profile | |

`<when>` accepts `[datetime]` strings, e.g. `-Start "2026-06-24 11:05" -End "2026-06-24 12:00"`.

## Rules & conventions

1. **Capitalize the first word** of every free-text field (title, accomplishment,
   blocker, task-note, standalone note, commentary). The module enforces this, but write it capitalized anyway.
   **Category and project are the exception: store them lowercase** (e.g. `development`,
   `webportfolio`) **unless the user explicitly asks for other casing** (e.g. `AI`).
   The module already lowercases these (with `ai`→`AI`); write them lowercase anyway.
   **Aliases:** `dev` means **`development`** — normalize it.
2. **`add` needs a Start.** If the user gives only an end time ("ending at HH:MM"),
   default the start to the **end of the last logged entry today** (check `log -Days 1`)
   so tasks chain without gaps. Confirm if the gap is large or ambiguous.
3. **Infer fields from history before asking.** When creating a task, if
   **category** or **project** is missing, first run
   `pwsh -File C:\Files\Dev\main\work-log\src\Suggest-WorkDefaults.ps1 -Title "<title>" -Json`.
   - If it returns `tier` ≠ `none`, **use the suggested `category`/`project`** (and
     `ado` if present); just state what you applied so the user can correct it. Prefer
     the top suggestion; mention an alternative only if `confidence` < 0.6.
   - Only if `tier` = `none` (no history for that title) **ask** the user for the
     missing field(s). Never silently guess without either history or the user.
   - **item (title)** must always come from the user — never invent it.
   (Time can still be inferred per rule 2.)
   - **A project is MANDATORY on every real task — never leave it blank.** This
     applies to every entry path (`start`, `add`, calendar/session miners, `edit`).
     **Enforce it as a pre-write gate, not an afterthought:** **never issue a `start`,
     `add`, or duplicate without an explicit `-Project`.** Resolve the project *before*
     the write — infer it (rule 3 via `Suggest-WorkDefaults.ps1`) or ask the user — and
     only then run the command. If you ever create an entry without one, treat it as an
     error and back-fill immediately. After any write, verify the project persisted
     (`search`/`log`) and back-fill it if missing. **Exemptions:** the 0-minute
     day-markers (`startday`/`endday`) need no project. **Lunch/breaks and `personal`
     entries** (e.g. "Away from work") take project **`n/a`** — never blank. **Any
     commute** takes category **`travel`** (and project `work` unless
     the user says otherwise).
4. **Verify before/after — confirm the data actually persisted.** Run `status` first when
   context is unclear; after a write, the command echoes the entry id (e.g. `+ Added #37`).
   Use that id for follow-up edits. **The echo is not proof the field was stored** — `edit`
   prints `Edited #N` (and `add` prints `Added #N`) even when a field is silently dropped
   (e.g. a long free-text `-Accomplishment`/`-Blocker` whose inline quoting trips up the
   shell). After every write that sets a free-text field, **read the entry back and check the
   field is present** (e.g. `search "<title fragment>" -Days 1` and confirm the `acc:`/note
   line, or `log -Days 1`). If it's missing, re-apply it by **passing the text via a
   PowerShell variable** (`$acc = "..."; wl.ps1 edit -Id N -Accomplishment $acc`) rather than
   inline, then re-verify.
5. **Correct obvious typos** in category/project/title (e.g. "Investigatoin" → "Investigation"),
   and tell the user what you changed so they can revert.
6. **"Start work log"** = the hosted dashboard at
   https://work-log.headlonglabs.com/app (sign in with Google or Microsoft).
   **"Recreate / rebuild the html"** = `dashboard` (just opens that URL — the page is
   always live).
7. **"Item N" = per-day position, not the global id.** When the user says "item 5"
   (or "task 3", or just "task 1"), they mean the **Nth entry of that day**, counting from **1** in
   start-time order — **this is exactly the `Id` shown per-day on the web dashboard**, which
   restarts at 1 each day and is **not** the WorkLog global id. Resolve it by listing the day's entries
   (`log -Days 1`, filter to the target date, sort by start) and mapping position N
   to its **actual global id**, then act on that id. This applies to **every** id-taking verb —
   `edit`, `stop -Id`, `switch`, `tasknote -Id`, and **`delete -Id`**. E.g. "delete task 1" →
   resolve today's 1st entry to its real id, then `delete -Id <thatId>`.
   **Verify the resolved id exists before deleting** — `delete` reports success even for a
   nonexistent id, so never pass a raw number straight through without resolving it first.
   **No day reference means today, with no fallback.** If today has no entries, treat
   "item N" as a no-op and say so; never resolve it against a prior day. (This once deleted
   the previous day's first entry.) Resolve against another date only when the user names
   one ("item 1 yesterday"). `log -Days 1` can come back empty late in the day; use
   `log -Days 2` and filter to the date yourself.
8. **Workday boundaries are enforced (the module throws on violation) — per-profile,
   controlled by each profile's `enforceWorkday` flag (see `references/profile.md`).
   By default **no profile enforces** (time bound OFF for all); opt a profile in with
   `profile <name> -Bounds on`. A profile with bounds OFF has no concept of start/end
   day, so none of these constraints apply to it:**
   - **Nothing can be logged until that day's `startday` marker exists** (bounds-on
     profiles only — a **bounds-off profile is exempt** and needs no start-of-day marker).
     If `start`/`add` errors with *"No start-of-day marker…"*, run `startday` (at the
     appropriate time) first, then retry.
   - **A task must fall entirely within the work-day window** (bounds-on profiles only). It **can't start (or occur)
     before the start-of-day marker**, and **can't start or end after the end-of-day marker**
     — applies to every entry path: `start`, `add`, `stop`, `edit -Start/-End`, duplicates,
     the session miners (`Get-CopilotWork`/`Get-VSCodeWork`), and the proactive proposer
     (`Suggest-CurrentWork`). A task that would fall **wholly outside** the day's bounds is
     rejected. Set/adjust the markers (`startday`/`endday -At <when>`) to widen the day if a
     task legitimately falls outside it. (To check/toggle a profile's bounds, use
     `profile [-Bounds on|off|default]`.)
9. **No overlapping tasks.** A new or edited task's time range must **not overlap** any
   existing task on that day (markers, which are 0-minute, don't count). Before any `add`,
   `start … -At`/`-End`, duplicate, or `edit -Start/-End`, list the day (`log -Days 1`,
   filter to that date, sort by start) and check the proposed `[Start, End)` against every
   other entry's `[start, end)`. Two ranges overlap when `Start < other.end` **and**
   `End > other.start`. If it would overlap, **do not write it** — tell the user which
   item(s) it collides with and ask how to resolve (e.g. shorten/move the new task, trim
   the existing one, or chain it after the last entry's end per rule 2). An in-progress
   task (no end) occupies from its start to *now* for this check.
10. **Never run WorkLog writes in parallel — one at a time.** Every write
    (`start`, `stop`, `add`, `edit`, `switch`, `delete`, `note`, `summary`, and the miners'
    `-Create`) is a **read-modify-write on the shared cloud state**, with no locking. Firing
    two writes concurrently (e.g. two `add`s in the same batched tool call, or across parallel
    shells) causes a **lost-write race**: both read the same base state, the second overwrites
    the first, and one entry silently vanishes (a tell-tale sign is **two writes echoing the
    same new id**, e.g. both `Added #82`). Always **await each write and verify it persisted
    (`log -Days 1`) before issuing the next.** Reads (`log`, `status`, `search`, the miners
    without `-Create`, `Suggest-*`) are safe to parallelize.
11. **Routine WorkLog writes do not require independent model review.** Run `start`,
    `stop`, `add`, `edit`, `switch`, `startday`, `endday`, `summary`, `tasknote`, `note`,
    and miner `-Create` operations directly after the normal overlap, bounds, project, and
    persistence checks above. **Explicit deletion/removal still requires a different-family
    independent review before the write:** `delete -Id`, `note -Remove`, or another command
    whose requested effect is to remove stored WorkLog data.
12. **A task with an end time cannot be paused.** Stop or close the completed time
    segment with status `done`; never use `-Status paused` on `stop` or `close`, or
    set `paused` on an entry that has an end time. When work resumes after a break,
    start a new task after the break. Verify the ended entry's time and status.

## Titles and accomplishments

Every entry needs both a short **title** and an **accomplishment**. Exempt: lunch and
breaks, entries with project `n/a`, and the `startday`/`endday` markers.

- **Title** (the dashboard "Item" column): a scannable label of about 3 to 7 words. No
  laundry lists, parentheticals, or `A; B; C` enumerations.
  Bad: `WorkLog dashboard UX: shift-click date range, modal dialogs, themed goal stepper, detached serve`.
  Good: `WorkLog dashboard UX improvements`.
- **Accomplishment**: the concrete things done, separated by `; ` or Markdown bullets.
  **Hard cap 50 words** for every accomplishment, however it was created. Lead with the
  outcome and cut the narrative. Existing entries often run 60 to 130 words; don't copy
  that length.
- **Long titles from the user:** split them. Keep a concise title and move the rest to
  `-Accomplishment` (or set it at `stop`, or later with `edit`).
- **Mined blocks:** `Get-VSCodeWork.ps1` and `Get-CopilotWork.ps1` title a block with its
  first message and set no accomplishment. Before logging or fixing one, read all the
  block's `user.message` events (`%APPDATA%\Code\User\workspaceStorage\<hash>\GitHub.copilot-chat\transcripts\*.jsonl`
  for VS Code, `~/.copilot/session-state/*/events.jsonl` for Copilot CLI; a block can span
  several files). Title the dominant theme and list what was done across the block.
- Prefer one well-formed accomplishment over many small task notes. Verify both fields
  persisted (rule 4).

```powershell
# Tidy an existing entry: short title, detail to accomplishment
$acc = "Shift-click date-range selection; in-page modals replace prompt/confirm; themed goal stepper; detached serve."
pwsh -File C:\Files\Dev\main\work-log\cli\wl.ps1 edit -Id <id> -Title "WorkLog dashboard UX improvements" -Accomplishment $acc
```

## Phrase triggers

Natural-language phrases that map to specific actions:

- **"find gaps" / "untracked time" / "what did I miss" / "what's unaccounted"** → run
  `pwsh -File C:\Files\Dev\main\work-log\src\Find-WorkGaps.ps1 -Json` (add
  `-Date <yyyy-MM-dd>` for another day). Present the gaps, then **offer to fill each one**:
  ask the user what they were doing, infer category/project via rule 3
  (`Suggest-WorkDefaults.ps1`), and `add` it with the gap's exact `-Start`/`-End` (so the
  new entries chain cleanly and never overlap per rule 9).
- **"fill gaps by extending preceding"** → run `Find-WorkGaps.ps1 -Json`, then extend
  each task immediately before a gap through the next entry's start. Preserve fixed-time
  entries such as lunch and meetings. For an opening gap with no preceding task, move the
  first task's start back to the start-of-day marker. Apply edits sequentially, verify each
  stored range, then rerun `Find-WorkGaps.ps1` and require zero gaps and zero overlaps.
- **"start of work day" / "end of work day" / "highlights"** → follow
  `references/day.md` (idempotent `startday`, the day recap, and the `Get-DayClose`
  readiness loop before `endday`).
- **"learning about &lt;x>"** → `start "Learning about <x>" -Category education -Project personal`.
- **"get calendar tasks" / "import my calendar" / "import meetings" / "log my meetings" / "calendar to worklog"** →
  use WorkIQ `fetch` on `/me/calendarView` for the requested local-time window
  (default: the whole local day), selecting event IDs, subjects, start/end, organizer,
  location, and any needed agenda fields. Do not use Outlook COM or
  `Import-CalendarDay.ps1`. Show a preview first. Add only meetings that have ended,
  using the subject and exact times returned by WorkIQ. Before each add, infer category
  and project from WorkLog history (rule 3), check the day bounds and overlaps (rules 8
  and 9), and ensure the meeting is not already logged. Ask for a project if history
  cannot resolve it. Add entries one at a time with an accomplishment, then verify each
  persisted before adding the next. Leave ongoing and future meetings unlogged until
  they end.
- **"prepare for work day"** → morning routine: show today's **calendar** through WorkIQ,
  surface overnight items to address, then `start` a prep task
  (`-Category admin -Project work`).
- **"since my last item" / "after my last task"** → use `start … -AfterLast` (auto-sets the
  start to the most recent session's end, so no overlap). Don't look up the prior end time manually.

## Operational conventions

- **Closing a task is one call.** Use `close "<accomplishment>" [-Id N] [-Issue G -RepoPath <repo> -CloseIssue]`
  — it bundles the gh-issue note + stop + a single dashboard rebuild. Don't call note/stop/dashboard separately.
- **GitHub-issue note format.** When a task maps to a GitHub issue, add a note with a markdown
  link `[#N Title](url)` plus **milestone, state, and commit hash**. To find the issue and
  attach it, follow `references/github.md`.
- **Prefer a single Markdown note** over many small notes — the dashboard note modal renders
  basic Markdown (bold, `code`, bullet lists, line breaks, links).
- **Logging from VS Code chat.** For "get vscode tasks" / "log my work from chat" / "what did I do in the last hour":
  run `pwsh -File C:\Files\Dev\main\work-log\src\Get-VSCodeWork.ps1 -Folder <repo> [-Date d | -LastMinutes N] [-GapMinutes 90] [-Json]`, present a
  numbered table (ID | work | start | end) — the script splits the session into blocks on idle gaps (`-GapMinutes`, default 90) —
  let the user pick an ID, then `-Create -Block <ID>` (logs the block with its exact start/end). Don't parse transcripts manually.
  - **Scan all repos, not just the cwd.** "get vscode tasks" means **every repo two levels under `C:\Files\Dev\` (i.e. `C:\Files\Dev\*\*`, e.g. `C:\Files\Dev\main\web-bookmarks`), excluding any folder named `clustergit`** — don't ask for / assume a single folder. Enumerate VS Code `workspaceStorage` (`%APPDATA%\Code\User\workspaceStorage\*\workspace.json`), keep the folders that match that pattern and have a `GitHub.copilot-chat\transcripts` dir, then run `Get-VSCodeWork.ps1 -Folder <repo>` against each for the target day (default today). Present blocks grouped by repo; if a repo has no transcripts for the day, skip it. If **no** repo has activity for the day, say so and surface the most-recent untracked block as a fallback.
- **Logging from a Copilot CLI session.** For "get sessions tasks" / "get session tasks" / "log my Copilot work" / "create tasks from today's session" / "what did I do in this session":
  run `pwsh -File C:\Files\Dev\main\work-log\src\Get-CopilotWork.ps1 [-Date d | -Current | -LastMinutes N] [-GapMinutes 30] [-Json]`.
  It reads today's `~/.copilot/session-state/*/events.jsonl` (default = all of today's sessions; `-Current` = the live one), chunks `user.message`
  events on idle gaps, and presents a numbered table. Pick one, then `-Create -Block <ID> -Category <c> -Project <p>`.
  - **Always add an accomplishment when logging session tasks.** Every entry created from a session (or via `add`/`stop` for one) must get a
    concise accomplishment (**≤ 50 words**) summarizing what was done, derived from the session content. Set it on `add`/`stop` with
    `-Accomplishment`, or back-fill via `edit -Id N -Accomplishment $acc` (pass the text through a variable per rule 4), then verify it persisted.
  - **Always show session times in local time, never UTC.** The Copilot session store's `created_at`/`updated_at` are UTC (ISO `...Z`); convert to
    the machine's local time zone before presenting any session task/time to the user, and label it local. (Local ≈ UTC minus the current offset.)
  - **ALWAYS present retrieved sessions as a Markdown table with exactly these columns, in this order: `ID | Start time | End time | Task`. This is
    mandatory and non-negotiable for every "get session tasks" / "retrieve sessions" style response — never a bulleted list, never a different column
    set, never HTML unless the user explicitly asks for it.**
    - `ID` = a sequential row number that **starts at 1** (1, 2, 3, …), not the session GUID.
    - `Start time` = `created_at`; `End time` = `updated_at` — **both converted to local time** and labeled local (never UTC).
    - `Task` = the session summary.
    - Group by local day when the results span multiple days (a separate numbered table per day, each restarting IDs at 1).
- **Non-overlap boundary (both getters).** By default both `Get-VSCodeWork.ps1` and `Get-CopilotWork.ps1` **trim every block to untracked time** —
  the day's existing WorkLog entries are subtracted, so proposed/created blocks never overlap what's already logged (a block straddling a tracked
  span is split or dropped, marked `[trimmed]`). Pass `-AllowOverlap` only if the user explicitly wants the raw, untrimmed blocks. Blocks shorter than
  `-MinMinutes` (default 10) are omitted.
  - **Trimming is now cross-profile by default (no double-counting).** `Get-WorkLogBusy` unions the busy intervals of **all** profiles
    (`work` + `home`), so a block is trimmed to time untracked in **any** log regardless of which `-Profile` you preview/log under — the
    17:18-vs-18:08 cross-profile double-count is fixed. Pass **`-ProfileOnlyTrim`** to restrict trimming to the target `-Profile` only (legacy
    behavior). You still pass the `-Profile` you'll log under (it sets where the entry lands and which markers apply), but the trimmed start no
    longer shifts between profiles. Use `-AllowOverlap` for raw, untrimmed blocks.
  - **Never combine `-Json` with `-Create`.** `Get-CopilotWork.ps1`/`Get-VSCodeWork.ps1` `return` on `-Json` **before** the create branch, so
    `-Json -Create` prints JSON and logs **nothing**. Use `-Json` only to read blocks; drop it when creating.
- **Proactive proposal (zero-entry logging).** For "what am I working on" / "log what I'm doing now" / "propose a task" / a scheduled
  proactive check: run `pwsh -File C:\Files\Dev\main\work-log\src\Suggest-CurrentWork.ps1 [-Json]`. It fuses **live signals** — the active
  Copilot CLI session (`inuse.*.lock`) + recent **git** commits/dirty trees across your repos + WorkLog state — into a single confirm-ready
  entry for the current untracked stretch (window = first activity after the last tracked time -> now, trimmed by the non-overlap boundary).
  It **stays silent while a task is already running** and infers title/category/project (reporting a `confidence` of high/medium/low). Show the
  proposal, let the user confirm/edit, then log with `-Create` (or `-Create -Title "..." -Category <c> -Project <p>` to override). Best used from
  a scheduled prompt: run with `-Json`; if `propose` is true, surface it; otherwise say nothing.
- **Dashboard is always live.** The hosted dashboard reads the cloud DB on each load, so
  any write is visible on refresh — there is no HTML file to regenerate.
- **Data caveat.** In the stored state, `current` must be a **scalar session id or `null`**,
  never `[]` — an empty array breaks `Stop-Work`.
- **Calendar.** Use WorkIQ for Outlook calendar reads. See the `calendar` skill.

## Common recurring tasks

| Item | Category | Project | Typical time |
|---|---|---|---|
| `Commute to campus` / `Commute home` | travel | work | user supplies the range |
| `Lunch` | lunch | `n/a` | user supplies the range |
| WorkLog / dashboard side-project work | development | `worklog` | logged under the `home` profile |

Add these with `add "<Item>" -Start <s> -End <e> -Category <cat> [-Project <proj>]`.

## Common operations

**Duplicate an entry.** "Duplicate item N [to item M] [ending at HH:MM]" creates a
**new** entry copying the source's **title, category, and project**. Resolve item N
to its id (per rule 7), read those fields, then `add` a new entry. Start chains from
the **end of the last logged entry** (rule 2); use the provided end time (the target
"item M" is just the resulting per-day position, computed automatically — you don't set it).

```powershell
# Duplicate today's item 4 into the next slot, ending 12:45
pwsh -File C:\Files\Dev\main\work-log\cli\wl.ps1 add "<copied title>" -Start "2026-06-24 12:20" -End "2026-06-24 12:45" -Category <copied-cat> -Project <copied-proj>
```

## Notes (date-bound, not time-bound)

Notes are things to remember tied to a **calendar date**, with **no start/stop time** —
distinct from time-tracked sessions. They live in the same WorkLog state (so they honor
the `work` / `home` profile split) and render to their own **notes-dashboard.html**.

- **"Create / jot a note", "remember this", "note that…"** → `note "<text>"`. Defaults to
  **today**; pass `-Date <yyyy-MM-dd>` for another day, `-Category <c>`, `-Tags a,b`.
- **Edit** → `note -Id <n> -Text "…"` (and/or `-Date -Category -Tags`).
- **Delete** → `note -Id <n> -Remove`.
- **View** → `notes` (rebuilds + opens the standalone dashboard, then prints recent notes;
  `-Days <n>` window). Notes **also appear as a section below the work log** on the
  web `dashboard`, with inline **+ Add note** and per-note edit/delete.
- Ask for **category** only if the user implies one; tags and category are optional for notes
  (unlike tasks, a bare note text is enough).
- **`tasknote`** is different: it attaches a note to a running/`-Id` **work session**, not a date.

```powershell
# Jot a date-bound note for today
pwsh -File C:\Files\Dev\main\work-log\cli\wl.ps1 note "Ask Sri about the ADR split" -Category followup -Tags bedrock

# Note for a specific date, then view the dashboard
pwsh -File C:\Files\Dev\main\work-log\cli\wl.ps1 note "Renew ADO PAT" -Date 2026-07-01
pwsh -File C:\Files\Dev\main\work-log\cli\wl.ps1 notes
```

## Examples

```powershell
# Begin a task now, linked to an ADO item
pwsh -File C:\Files\Dev\main\work-log\cli\wl.ps1 start "Fix MS Sales pull" -Ado 435324 -Category development

# Stop the open task with an accomplishment
pwsh -File C:\Files\Dev\main\work-log\cli\wl.ps1 stop "Patched view, validated row counts"

# Back-fill a finished meeting, chaining from the last entry's end time
pwsh -File C:\Files\Dev\main\work-log\cli\wl.ps1 add "AI In-the-middle weekly open session" -Start "2026-06-24 12:00" -End "2026-06-24 12:30" -Category meeting -Project AI

# Fix a field on an existing entry
pwsh -File C:\Files\Dev\main\work-log\cli\wl.ps1 edit -Id 38 -Project AI

# Refresh dashboards
pwsh -File C:\Files\Dev\main\work-log\cli\wl.ps1 dashboard
pwsh -File C:\Files\Dev\main\work-log\cli\wl.ps1 serve        # live-edit ("start work log")
```
