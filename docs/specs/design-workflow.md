# Design workflow v2

Status: approved by the owner, 2026-11-03; revision 3 the same day (design grilling, install set, bottom-up build); revision 4 the same day (surfaces, one routing table with an agent column, craft passes, outcome loop); revision 5 the same day (design-md routed, D24).
Evidence: `~/.pi/artifacts/design-retro/` (plan.md, owner-corrections.md, skill-overlap.md, grill-flow.md, builder-runs.md, sessions.tsv).

## Problem

design-craft is a phase router with a 34-skill map. It leaves skill loading to the model, so behaviour depends on the model:

- Opus builders loaded no skill text in 6 of 8 runs since 2026-10-23.
- Sonnet builders load only the skills the brief names.
- GPT builders load every mapped skill in batches. The tool-result cap cut about 45% of that text, and the runs then hit the 3600 s limit.

The rules that every build needs left the injected file on 2026-10-23 (commit 1f2fff7). Since then, 3 of 14 builders opened `reference/app-ui.md`. The 34 mapped skills contradict each other in 18 places. 25 of them were not read in 19 sessions.

Direction works when the owner sees prototypes. The 3 recent sessions that showed prototype rounds reached approval in 4 rounds, 20 to 35 min, $4.60 to $6.17. The owner rejected options offered only as words in 4 sessions.

## Goal

The design agent works a design tree with the owner in rounds of prototypes, then builds the decided parts from the bottom up with design-builders. Each part loads only the skills its question needs, on every model. Every run verifies its result and leaves a report.

## Decisions

- **D1 Workflow.** design-craft is a workflow: design grilling (D14), then a bottom-up build (D15). It is injected into the design and design-builder agents. Write it new from the writing-for-agents guide.
- **D2 No brief template.** Intake lists what the agent must find before its first edit. Remove `~/.pi/agent/templates/design-brief-template.md` from both agent descriptions.
- **D3 Names, not paths.** The router names skills as plain words. Never use backticked slash tokens; pi-better-skills would inject those bodies.
  - Lookup order: the harness skill list; then `<root>/<name>/SKILL.md` under ~/.pi/agent/skills, ~/.agents/skills, ~/.claude/skills, ~/.codex/skills; else record the skill as missing and continue the step.
  - `design-craft/skills.md` lists each routed skill with its question, source and install command (from `~/.agents/.skill-lock.json`), split into core and optional (D13), plus the platform skills and the skills out of the router.
  - emil-prototype is Emil Kowalski's prototype skill under a new name; mattpocock/skills already has a prototype skill.
- **D3a Loading.** Routed skills load by file reads when their trigger fires. If the eval shows missed or extra loads, add a small trigger extension: the agent writes a `TRIGGERS:` line, and the extension loads the mapped skills through the deliver API on the owner's pi-better-skills fork (branch feat/skill-delivery-api). The pi-better-skills index mode is deferred.
- **D4 build-design-library** leaves the design router and both agents. The owner starts it for a library project.
- **D5 laws-of-ux** stays a separate skill, loaded on its triggers, rewritten from the writing guide.
- **D6 design-qa owns Verify (D35 report evidence).** DONE needs the scanner exit and one PASS, FAIL or N-A line per Gate 1-11 in VERIFY, with evidence or an N-A reason and no unresolved failure. "## Static checks" run on every job; "## Live checks" run when a browser is allowed. New render probes for overflow, wrapping, overlap and sibling alignment. Gate 8: wrap titles, money and metric labels; control labels stay on one line; truncate only in cells whose width the design fixes.
- **D7 Stageshow is a leaf with its own gate.** Inside the stage, stageshow's rules win (window chrome, placeholder bars, literal colors, illustrative data). film.mjs checks the stage; design-qa and agent-browser check the host page. kit/ and the demo folder go on the scanner allowlist. AGENTS.md gets one exception line for film.mjs.
- **D8 No owner-defaults file.** Project preferences go into that project's DESIGN.md through the owner's verdicts.
- **D9 Route by question** (table below). Skills that answer distinct questions keep a route.
- **D10 Time.** The 3600 s limit stays. Report draft at the end of Sort, before the first edit, updated after each step. When time runs short, cut scope, not steps. PARTIAL carries a reason: time, gate-open, decision or scope.
- **D11 Headless runs** skip any skill's "Initial Response" or reply-and-wait step.
- **D12 One skill per read call**, whole, unless the route names sections.
- **D13 Install set.**
  - D34 adds five core skills from their authors: raphaelsalaja/skills (keyboard, match, frames, icons) and emilkowalski/skills (remove-animations). The Playful-Design/router bundle and Raphael’s always-on principles stay out.
  - Core: FasalZein/design-skills (design-craft, design-qa, laws-of-ux), jakubkrehel/skills, emilkowalski/skill, benjitaylor/skills (stageshow), Leonxlnx/taste-skill (design-taste-frontend), vercel-labs/agent-browser (the official skill), and the agent-browser CLI on the Chrome engine.
  - Optional, used only when installed and their trigger fires: shadcn and coss (the project uses them), mattpocock prototype (a logic question), copywriting (marketing copy), design-md (no DESIGN.md or a weak direction; needs the dmd CLI and its vault, D24).
  - Dropped (owner, 2026-11-03): the pencil-design route. It needs a Pen MCP server that is not confirmed on this machine, and its skill update failed on 2026-11-03. It has no routing row, no skills.md row and no eval expectation.
  - Out of the router (stay installed for manual use): impeccable, grill-design (design-craft carries its own loop), make-interfaces-feel-better, animation-vocabulary (owner choice), hallmark, coss-particles.
  - Platform skills, not routed: animate-expo and write-swift. The workflow verifies web UI only; they route when a native track with its own checks exists.
- **D14 Design grilling (attended).** The design agent interviews the owner like grilling, with prototypes as the questions.
  - Tree levels: product, then screens and flows, then component groups, then components, then primitives (color, type, spacing, radius, motion tokens).
  - The root is the level of the requested scope: a section starts at the section, a page at the page, a product at the product. Rounds go down only through levels that still have open decisions; DESIGN.md, approved tokens and existing components close decisions. A small section can finish in one round; a whole page usually needs the page, its sections, open components, and a primitives sheet when it adds tokens.
  - A round asks the whole frontier at once. Each question shows prototypes and a recommended answer. Prototypes: one standalone HTML file per round with a picker and real product data, screenshot at desktop and phone width, then opened for the owner. The owner decides through ask_user.
  - Facts come from children, never from the owner: researcher for reference products, competitors and domain data; scout for the existing code.
  - design-taste-frontend deals the top-level options and supplies the house rules.
  - D35: a screen or page structure inferred from a verdict stays open until shown in a round or named by the brief; it never closes inside the approval question.
  - Each verdict goes into DESIGN.md when it is made. Done when the frontier is empty and the owner approves DESIGN.md as written.
- **D15 Bottom-up build.** Primitives, then components, then screens. The design agent sends decided, independent parts to design-builders with the DESIGN.md path. Each part passes design-qa before a higher level uses it.
- **D16 Open parts stop headless runs.** A builder never decides an open part. It stops on that part with a DECISION NEEDED block, and the parent asks the owner. There is no self-picked direction.
- **D17 Children of the design agent:** scout, researcher, design-builder.
- **D18 Surfaces.** The router sorts work by surface, so `design-craft/surfaces/` holds one file per surface: app-screen, public-page, illustration. A Figma file or a design image is a source, not a surface: build-design is a trigger row. The headings "Craft floor" (SKILL.md) and "Project Context Scan" (surfaces/app-screen.md) keep these names; design-qa scanner hints point to them.
- **D19 One routing table with an agent column** (design | builder | both). Both agents see the whole table and act only on their rows. Each skill has one row; its meaning lives there. D34 adds five narrow triggers, bringing the routed skill count from 34 to 39 (excluding the researcher child agent). The pencil-design row is dropped (D13, owner 2026-11-03).
- **D20 Craft passes per level.** Each level has a fixed pass list; each pass is one skill used as a lens, run by the agent its row names. A part is done when every pass of its level has a result: applied (skill loaded; what changed) or n/a (an observable fact). A pass that does not apply loads nothing. A component group (for example, a page section) runs the Screen and the Component passes; a pass that does not fit records n/a. The report carries a PASSES line. D35: each entry is named by its skill, not its concern. Only that skill's own text covers its pass, including a reference file its routing row names; another skill's file cannot stand in for it. No verify.sh coverage lint. D38: a third result, `not run: <reason>`, records an installed pass skill that was not read; it leaves the part open and its RESULT PARTIAL.
- **D21 New routes:** interface-review (builder; the part changed existing UI: review its own diff for regressions before reporting); find-animation-opportunities (design; after a screen is built, a motion round: the owner picks proposals, builders apply them with animate); improve-animations (design; the owner asks to improve existing motion: an audit plus plans that builders run).
- **D22 Outcome loop.** `evals/retro/index.sh` and `compliance.sh` index design and design-builder sessions. A skill counts as loaded when its text came back in a tool result (its frontmatter `name:` line), never by a path in call arguments. A routed reference-file read also counts when the returned text matches that file on disk, as implemented by index.sh. After each batch they report passes run, skills that changed results, cost, peak context and owner corrections. D35: compliance.sh reads multiline LOADED and PASSES blocks, prints one mismatch per applied entry without its named skill in index.sh evidence (including concern-named entries), and exits non-zero on any mismatch.
- **D23 Design agent skills (owner, 2026-11-03).** The design agent loads every installed skill, so the owner can invoke any of them by command in the pane. skill-gate shows its model no catalog (PI_VISIBLE_SKILLS=none in the agent's env block); routed skills still load by file read. design-builder keeps design-craft as its only skill.
- **D24 design-md routes for the design agent (owner, 2026-11-03).** design-md (the owner's DMD CLI skill) leaves "Out of the router" for the optional set (D13): it needs the dmd CLI and its style vault.
  - Trigger, Product level, agent design: the project has no DESIGN.md (`dmd create`), or the brief calls its direction weak (`dmd improve`). It runs after Gather facts.
  - Follow the design-md skill for the command workflow. direction.md keeps the vault discovery and outside-repo `--archive <vault>` setup that skill does not yet cover. Improve writes `.design-md/improve.md`, preserving the existing DESIGN.md.
  - Its reference styles feed the first grilling round; when they do not fit the product (Harbor eval: 6 brand and marketing sites for a warehouse tool), its DESIGN.md stays a draft and the design-taste-frontend draw leads the first round. direction.md maps its output into the DESIGN.md template; each value stays open until the owner's verdict.
  - A design-builder with no DESIGN.md stops at intake with the DECISION NEEDED block (D16) and never runs design-md.

**D33 Published browser route (owner, 2026-11-04).** Route every browser step to the official agent-browser skill from vercel-labs/agent-browser. Its stub loads `agent-browser skills get core`; install it with `npx skills add vercel-labs/agent-browser -g -s agent-browser`. Published commands use `agent-browser`. Screenshots count only from Chrome; machines configured for another engine set `AGENT_BROWSER_ENGINE=chrome` on every call or use a local wrapper. browser-checks remains an optional local rule set, not a published dependency. This supersedes D13’s exclusion of the stub.

**D34 Author skills, one router (owner, 2026-11-06).** Keep design-craft as the only router. The Playful-Design/router comparison found a dispatcher over copied skills, not a replacement workflow: its bundle risks a prototype name clash, ship pushes, and always-on principles that overlap the better-* passes. Install only keyboard, match, frames and icons from raphaelsalaja/skills, and remove-animations from emilkowalski/skills. Their five trigger rows are recorded below; better-accessibility remains a pass. skill-gate hides the model catalog; the routing conditions, not installation alone, decide file reads (D3a, D23).

The author’s remove-animations edits code. In this workflow the design agent audits and hands removal plans to builders, who apply the cuts with the animate pass, as with improve-animations. The match route requires an exact recreation, not merely inspiration; it supplements explain-interface and build-design. The icons route requires missing glyphs, not reuse of the existing set. These narrower routes take precedence over the authors’ broader invocation descriptions.

**D35 Cold-storage retro (owner, 2026-11-06).** Tighten pass evidence (D20, D22), per-gate Verify reporting (D6), and inferred structures (D14). The app-screen design-taste-frontend route runs references/app-screens.md, "2.7 The check": `node <skill>/scripts/lint.mjs --app <source files or folder>` and `node <skill>/scripts/inspect.mjs --app <url or path/to/index.html>`. Agent-file final-message rules are a separate slice; the proposed single-file builder exception was not accepted.

**D36 Design-craft trims (owner, 2026-11-06).** Keep one routing table with its agent column (D19). Delegate the DMD command recipe to its skill; keep D24 policy in the route and uncovered vault setup in direction.md. Builders read Gather facts only; attended design-agent grilling steps 2-5 live with the round mechanics in direction.md, with their completion criteria unchanged. Remove negative trigger restatements, preserving independent route and agent boundaries. design-craft is the published home for the report draft lifecycle, process cleanup, and final-message field block; local agent-file duplicates are removed separately. The Craft floor, PASSES evidence rule and per-gate Verify rule stay unchanged.

**D37 Routing repair (retro of 529 sessions, 2026-12-08).** The installed design-taste-frontend (tasteskill 2.5) dropped references/app-screens.md, lint.mjs, inspect.mjs, draw.mjs and the app-screen house rules, and sessions read the missing files. Its routes now name only sections and scripts it ships: a Product row for the direction (design) and a Screen row for the house rules on a public page (both); on an app screen both record `n/a: app screen`, and the app-screen surface decides the look. One skill may hold one row per level. `scripts/check-routing-targets.mjs`, run by verify.sh, fails when the table or a surface file names a file, script or section that the installed skill lacks; a skill installed nowhere is listed, and fails only with `--strict`. Lookup tries every folder before `(missing)`; an installed skill not read is `(not run: <reason>)`. gridlines becomes a Screen pass (both) and imagegen an Any trigger (both). The Report template puts each LOADED and PASSES form on its own line.

**D38 Not run (parent decision on the routing-repair review, 2026-12-08).** A PASSES entry has three forms: `applied: <change>`, `n/a: <observable fact>` and `not run: <reason>`. An installed skill that was not read is recorded as not run (a fired trigger: `(not run: <reason>)` in LOADED). A part with a not-run pass or fired trigger is not done: its RESULT is PARTIAL. evals/retro/passes.jq reads the third form; evals/score.sh fails such a pass as `not run`, and adds `DONE` when the run still claims DONE. The design-md fallback and direction.md name the Product row's option source for the surface instead of a taste-skill draw. design-qa's judgement rows no longer yield to taste-skill house rules that the installed skill does not have.

## Routing by question (D9, D19, D20)

Pass rows run on every part of their level; trigger rows fire on their condition. design-craft/SKILL.md holds the live table with a Notes column; this is its decided content.

| Level | Pass or trigger | Skill | Agent |
|---|---|---|---|
| Product | Pass: which overall look? | design-taste-frontend | design |
| Product | Pass: reference products, competitors, domain data | researcher (child agent) | design |
| Product | Pass: how was a site the owner names built? | explain-interface | design |
| Product | Trigger: the project has no DESIGN.md (create), or the brief calls its direction weak (improve) | design-md (optional) | design |
| Screen, flow | Pass: house rules on a public page | design-taste-frontend | both |
| Screen, flow | Pass: navigation, forms, multi-step flows, destructive actions | laws-of-ux | both |
| Screen, flow | Pass: shared edges and centre lines across the screen's containers | gridlines | both |
| Screen, flow | Pass: what here should move? | find-animation-opportunities | design |
| Screen, flow | Pass: a review across domains | better-interface | builder |
| Screen, flow | Trigger: a product illustration or demo on a page | stageshow | both |
| Screen, flow | Trigger: a state model or logic question is open | prototype (optional) | design |
| Screen, flow | Trigger: a Figma file or a design image is the source | build-design | builder |
| Screen, flow | Trigger: the brief names a screen or component to recreate exactly | match | builder |
| Screen, flow | Trigger: the owner asks to improve existing motion | improve-animations | design |
| Screen, flow | Trigger: the owner says motion is too much or the app feels slow | remove-animations | design |
| Component | Pass: structure, density, emphasis, type or voice, while the form is open | variant | design |
| Component | Pass: motion or interaction feel, while it is open | emil-prototype | design |
| Component | Pass: custom controls, dialogs, focus, keyboard | better-accessibility | builder |
| Component | Pass: labels, errors, empty states, confirmations | better-writing | builder |
| Component | Pass: states, one at a time | state-machine | both |
| Component | Pass: renders data: worst-case fixtures and fixes | break-ui | builder |
| Component | Pass: changed motion code | review-animations | builder |
| Component | Pass: the part changed existing UI | interface-review | builder |
| Component | Trigger: every scenario on one page, for one look | break | design |
| Component | Trigger: toasts with sonner | ask-sonner | builder |
| Component | Trigger: the project uses shadcn (components.json) | shadcn (optional) | builder |
| Component | Trigger: the project uses coss or Base UI | coss (optional) | builder |
| Component | Trigger: a new UI library is needed | pick-ui-library | design |
| Component | Trigger: a custom control or dialog ships | keyboard | builder |
| Primitive | Pass: palette, semantic tokens, contrast, dark mode | better-colors | builder |
| Primitive | Pass: type scale, font loading, wrapping | better-typography | builder |
| Primitive | Pass: spacing, grouping, responsive, RTL | better-layout | builder |
| Primitive | Pass: radius, shadow, border, icons | better-ui | builder |
| Primitive | Pass: motion tokens and new animations | animate | builder |
| Primitive | Trigger: springs, gestures, drag, sheets | apple-design | builder |
| Primitive | Trigger: a motion feel call | emil-design-eng | builder |
| Primitive | Trigger: the work draws icons missing from the current set | icons | builder |
| Any | Trigger: phone users | mobile-native | both |
| Any | Trigger: marketing copy | copywriting (optional) | both |
| Any | Trigger: the part needs a generated bitmap: photo, illustration, texture or mockup | imagegen | both |
| Verify | Pass: every part | design-qa | both |
| Verify | Trigger: any browser step | agent-browser | both |
| Verify | Trigger: the owner reports jank, or the part adds a gesture | frames | builder |

## Architecture

- `SKILL.md`, injected: sort the work (surface: app-screen, public-page, illustration; scope level; attended or headless); the craft floor; Gather facts and the pointer to attended design-agent grilling; the build steps with craft passes; Verify; the report; the routing table with its agent column; D3, D10, D11, D12 and D16. Every step ends on a checkable done-condition.
- `surfaces/<surface>.md`: surface rules. app-screen carries the Project Context Scan, the Design Decision Gate and the unique recipes from the old reference files (app shells, lockups, settings, loading tiers, charts, the color kernel, font fallback metrics, sizing and surfaces, density and elevation, the spacing pass), each behind its own trigger. public-page names the design-taste-frontend sections. illustration carries the stageshow hand-off fields.
- `direction.md`, design-agent only: grilling steps 2-5 after Gather facts; DMD vault setup missing from the routed skill; round mechanics (prototype file, picker, screenshots, open, ask_user pattern with "take parts from others"), the DESIGN.md template, and the mapping of a DMD-generated DESIGN.md into it (D24).
- `skills.md`: the install table, core and optional; platform skills; skills out of the router.
- `evals/retro/`: index.sh, compliance.sh and a README on running them after a batch (D22).
- `reference/` is deleted after its unique parts move.

### Report format

The final message copies the report’s full field block (RESULT through ARTIFACT), even when the brief asks only for a RESULT line; prose may follow. Before completion, stop every process started and confirm its child processes and listening ports are gone.

```
RESULT: DONE | PARTIAL (time | gate-open | decision | scope) | BLOCKED
WORK: <surface>, <scope level>, <attended | headless>
DIRECTION: <DESIGN.md path> | <open parts sent to the owner>
LOADED:
<trigger> -> <skill>
<trigger> -> <skill> (not run: <reason>)
<trigger or pass> -> <skill> (missing)
PASSES:
<skill> -> applied: <change>
<skill> -> n/a: <observable fact>
<skill> -> not run: <reason>
VERIFY: static <scanner exit, typecheck>; live <screenshot folder> | not allowed: <brief line>
Gate <n>: PASS | FAIL | N-A — <evidence or reason>, one line per Gate 1-11
FILES: <changed paths>
OPEN: <items> | none
ARTIFACT: <absolute path>
```

### Agents

- **Both:** frontmatter settings, role, implementation rules (keep the styling method, commit to the current branch), spawning and report. No brief path. No workflow text: the injected router holds it.
- **design:** attended; runs D14 and D15. Every skill loaded, empty model catalog (D23). Children: scout, researcher, design-builder.
- **design-builder:** headless; builds decided parts; D16. Allowlist: design-craft only.

## Acceptance

1. `bash scripts/verify.sh` is green with new checks: every routed skill resolves under a D3 root on this machine or is marked optional; the floor rules are in SKILL.md; no backticked slash tokens in design-craft; the router names no skill outside the routing table, the surface files, skills.md and the D35 Craft passes evidence rule; every routing row has a Pass or Trigger kind and an agent (design | builder | both), one row per skill and level; every file, script, section and step the routing table and the surface files name inside an installed skill exists (D37); `design-craft/surfaces/` holds app-screen, public-page and illustration with the two named headings; `design-craft/reference/` and `jobs/` are gone.
2. The design-qa contract tests and the live probe tests are green.
3. Both agent descriptions contain no brief path; the design-builder allowlist is design-craft only; the design agent loads every skill with an empty model catalog (D23); the design agent can spawn researcher.
4. Eval on the fixture app: 3 headless part briefs (a primitive set, a component, a screen) with a fixture DESIGN.md, x 3 models (Opus, Sonnet, GPT). In every run: every fired trigger's and applied pass's skill text appears in a tool result; no unfired, n/a or other agent's skill appears; PASSES has a result, applied or n/a, for every pass of the part's level (a `not run` pass fails the run, D38); the static checks ran; a report exists, including runs that hit the time limit; screenshots came from the Chrome engine. Report cost and peak context against the sessions.tsv baseline. Plus one attended design-grilling session with the owner on the fixture.
5. The installed copies in `~/.agents/skills` (design-craft, design-qa, laws-of-ux) match the repo after install.
6. design-md routes for the design agent only: its Routing table row names the agent design, every eval expected file forbids it, and a design-builder with no DESIGN.md reports DECISION NEEDED (D24).

## Slices

1. This spec.
2. design-craft: SKILL.md, surfaces/, direction.md, skills.md, fold and delete reference/, verify.sh checks, evals/retro/.
3. design-qa: static and live split, render probes, Gate 8, before-and-after screenshots, tests.
4. laws-of-ux rewrite.
5. Agent files, the AGENTS.md stageshow exception line, researcher as a design child.
6. Eval harness and runs on `evals/fixture` (Vite, React, Tailwind, shadcn).
7. README and install.

## Out of scope

- pi-better-skills index mode; the pi-subagents time-contract wording; the env-wrap `.envrc` approval in the Travelicious runbook (an owner action); build-design-library and hallmark content.
