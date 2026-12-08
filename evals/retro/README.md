# Retro scripts

Four scripts measure how design and design-builder child sessions used design-craft, and how ordinary sessions edit UI. Run them after each batch of design runs, then compare against the last batch.

## Run

```
bash evals/retro/index.sh                      # writes ~/.pi/artifacts/retro/sessions.tsv
bash evals/retro/compliance.sh 2026-10-23T13   # sessions since that start time
bash evals/retro/clock.sh                      # time measures over the index's sessions
bash evals/retro/ui-edits.sh 2026-11-08        # UI edits in root and worker sessions since that date
```

`clock.sh [sessions.tsv]` reads the session list (agent and file columns) from an index.sh TSV, so it can run over an older index's sessions. `ui-edits.sh [SINCE]` reads every session file whose name sorts on or after SINCE, and design-craft/SKILL.md of this repository (or `DESIGN_CRAFT=<path>`). Both exit 1 on an unreadable input or session file.

Both take optional arguments: `index.sh [OUT.tsv]`, `compliance.sh [SINCE] [sessions.tsv]`. Set `PI_SESSIONS_DIR` to read sessions from a folder other than ~/.pi/agent/sessions. They need `jq` and `rg`. Relative paths resolve against your current directory. Both exit 1 on an unreadable input, a failed write or a `PARSE_FAIL` row; a valid empty index exits 0. Compliance also exits 1 when an applied PASSES entry has no matching skill in the index evidence, with one `MISMATCH` row per entry. Entries name skills, not concerns: `States -> applied` is a mismatch even when state-machine was loaded. Tests: `bash evals/retro/tests/run-tests.sh` (scripts/verify.sh runs them).

## Compliance reports

Compliance reads LOADED and PASSES blocks with entries on the label line or on following lines, including bullet lists. For each applied pass it uses the index's `skills_returned` evidence, including matched routed reference-file reads, not the LOADED claim. Another skill's file covers no pass except its own. Rebuild the index after a session changes.

The final RESULT message with a PASSES field is the report. Otherwise compliance uses a frozen `<session without .jsonl>.report.md` beside the session, then the last direct `write` to the final ARTIFACT path, then the final message. Copy reports written through codemode beside their frozen sessions before checking them; compliance does not parse JavaScript source or guess a report path. This frozen-report fallback matches the scoring workflow; index.sh keeps its existing pass-count source. Compliance recalculates its displayed pass counts from the selected report.

## What they count

- **Skills returned**: a skill counts as loaded when its whole body was put in front of the model by the owner or the launcher: an owner `/skill:name` (a custom message of customType `skill`, by `details.skills[].name`), or a `<skill name="...">` line in a user message closed by a later `</skill>` line (inject-skills). A `<skill name>` quoted inside other text does not count. Otherwise only when its text came back in a tool result, matched in the text as stored and again after decoding its JSON-escaped string literals (up to two levels, as pi-better-skills' skill-load-evidence.ts; a codemode result serialised as JSON): a frontmatter block that holds its `name:` line and a `description:` line, in any order (or a `name:` line directly followed by `description:`), or a named-section read of its SKILL.md whose result holds a markdown heading, or a read of one file under `skills/<skill>/references/` whose returned lines match that file on disk (at least 3 lines of 8 or more characters, and at least half of the returned lines). A SKILL.md or reference path in a call argument alone does not count: the read can fail, the tool-result cap can cut it, or the path names a template.
- **Passes**: the `<pass> -> applied: <change>` and `<pass> -> n/a: <fact>` entries of the PASSES field, kept with name, status and change. The source is the last `write` of the report artifact that the final RESULT message names in ARTIFACT; without one, the final message. The first entry may sit on the PASSES: line. A note in parentheses between the status and the colon (`applied (+ fix): <change>`, `n/a (<note>): <fact>`) keeps the status; the passes column drops the note. An unfilled template entry (an empty change, or one that starts with `<`) is not an outcome; `<` and `>` later in a change are text. A report changed only by `edit` or `bash` after its last `write` is read as of that write.
- **Result**: the final RESULT message's value; a template line with `|` alternatives reads `none`.
- **Cost, peak context, duration, errors** from the session's assistant messages. A session with a timestamp that jq cannot parse gets a `PARSE_FAIL` row, also when it is the only timestamp.
- **Owner corrections**: `followups` (user messages after the launch brief) and `asks` (ask_user tool calls, direct or as `tools.ask_user(` inside codemode; prose mentions do not count).
- **Checks**: scanner runs, screenshots, agent-browser-chrome versus plain agent-browser commands, typecheck runs.

- **skill_context** (column after `file`): skills whose folder a successful tool result names in `<skill_dir>.../<name></skill_dir>`, the mark pi-better-skills adds to a SKILL.md read it handled (design-routing spec Part 6 row 1; routing-options.md F3). Filter by the routing table for "routed skill". **skill_probes**: calls whose arguments hold an `ls`, `find`, `wc` or `test` on a path under a `skills/` folder (routing-options.md F4).
- **design-routing records** (spec Part 6 "Records"; entries of type `custom`, customType `design-routing`, read from `data`):
  - `routing_notes`: note records with noteKind `level` or `trigger`.
  - `rows_fired`: the distinct `facts.traces[]` rows of fact records, as `Level:skill` joined by `;` (a Level holds a comma).
  - `rows_loaded`: the fired rows whose skill is in skills_returned.
  - `claim_notes`: note records with noteKind `claim`. `claim_notes_fixed`: claim notes where no name flagged by the last fact before the note (`facts.report.flagged` or `facts.final.flagged`) is still an applied PASSES entry without its skill text at the end of the session (entry name: the text before the first space or `(`).
  - `final_only_claims`: distinct names in `facts.final.flagged` (claims made only in a final message, recorded at agent_before_settle).
- **clock.sh** (spec Part 6 row 4; zero-skill-and-loading.md finding 1, builders-not-done.md finding 1): `loaded_time`, final LOADED fields (in the final RESULT message, else the last assistant text with one) that hold the word time; `partial_time_early`, design-builder runs whose final message reads PARTIAL for time, with no user message after the brief, that ended before timeout x timeoutWarnThreshold of their launch metadata, out of all design-builder PARTIAL (time) runs; `guess_ratio`, every "N minutes gone / in / used / elapsed / passed" in a thinking block divided by the minutes since the file's first timestamp, with its median and the bands above 1.5x, 0.67-1.5x and below 0.67x. One `PARTIAL_TIME` line per run names it.
- **ui-edits.sh** (spec Part 6 row 5; root-ui-work.md): roots are session files with no parentSession outside /tmp and /private/tmp; children are files whose parentSession is a root. A UI edit is an edit or write (direct, or `tools.edit`/`tools.write` in codemode) of a path that matches design-craft's frontmatter `globs`, minus `*.test.*` and `*.spec.*`. A session has a design skill when a design skill (design-craft, a Routing-table skill, gridlines, hairline-*, frontend-design, motion-*) shows in a `<skill_dir>` of a tool result, a `<skill name>` of a user message, an owner `/skill:` message, or a `skills/<name>` path in a tool call. It prints UI edits per actor, the share made in sessions with no design skill, worker children with UI edits and how many read a design skill, and roots with a design-routing `ui-edit` note followed by a design or design-builder launch. No hand curation: compare its numbers with its own earlier runs.

The summary groups runs by agent and model. Compare `zero_skill_runs`, `skills_mean`, cost and peak context with the previous batch.
