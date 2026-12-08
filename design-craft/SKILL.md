---
name: design-craft
description: "Design workflow for UI work: sort the work, grill the design with prototype rounds, build the decided parts bottom-up, verify each part, report."
globs: ["**/*.tsx", "**/*.jsx", "**/*.vue", "**/*.svelte", "**/*.html", "**/*.css", "**/*.scss"]
disable-model-invocation: true
---

# Design workflow

**Design grilling** turns the open decisions into an approved DESIGN.md, with the owner, in rounds of prototypes. The **bottom-up build** then builds the decided parts, primitives first; each part passes Verify before a higher level uses it. Every run starts with Sort and ends with the Report.

## Sort the work

1. **Surface.** Read the surface file of each surface in the work, once; a surface file names the parts that wait for a trigger. A public page with a product demo slot has two surfaces. A Figma file or a design image is a source, not a surface: its Routing table row applies.

| Surface | When | Surface file |
|---|---|---|
| app-screen | A screen people work in: dashboard, admin, settings, form, inbox, editor | [surfaces/app-screen.md](surfaces/app-screen.md) |
| public-page | A page people read and scroll: landing, marketing, pricing, docs home | [surfaces/public-page.md](surfaces/public-page.md) |
| illustration | Faux product UI for a page slot, still or animated | [surfaces/illustration.md](surfaces/illustration.md) |
| library | A design system or component library build | None: stop and report it; the owner starts build-design-library |

2. **Scope level.** The level of the largest unit the work asks for: product, screen or flow, component group, component, or primitive (color, type, spacing, radius, motion tokens). A section of a page is a component group. A component group runs the Screen and the Component passes; a pass that does not fit records n/a.
3. **Mode.** **Attended**: the owner answers in this session through ask_user. **Headless**: no one answers; the brief is the owner's word.
4. **Report draft.** Write it under your artifact directory in the Report format, before the first edit; update it after each step.

Done when the draft holds the WORK line, the surface files are read, and LOADED lists every fired trigger as `(pending)`.

## Loading a skill

- **Your rows.** Both agents see the whole Routing table and act only on the rows whose Agent cell names them or reads `both`.
- **Passes and triggers.** A **pass** row is a lens every part of its level gets (Craft passes). A **trigger** row fires when its condition is observable in the brief, the repo or the part you build. Load a skill when the step that needs it starts, and only then; a pass that does not apply loads nothing.
- **Lookup by name.** Try every folder before you call a skill missing: the harness skill list (in pi, the location in available_skills), then `<root>/<name>/SKILL.md` for each root ~/.pi/agent/skills, ~/.agents/skills, ~/.claude/skills and ~/.codex/skills. One command tries all four roots: `ls ~/.pi/agent/skills/<name>/SKILL.md ~/.agents/skills/<name>/SKILL.md ~/.claude/skills/<name>/SKILL.md ~/.codex/skills/<name>/SKILL.md 2>/dev/null`. Read the first hit.
- **Record the outcome.** `<name> (missing)` in LOADED means the skill is installed in none of these folders; continue the step. An installed skill you did not read is not run: a fired trigger reads `<trigger> -> <name> (not run: <reason>)` in LOADED, a pass reads `<name> -> not run: <reason>` in PASSES. A part with a not-run pass or fired trigger is not done: its RESULT is PARTIAL, with the reason time or scope.
- **One skill per read call**, whole, unless the row's Notes name sections. A batch read loses text to the tool-result cap.
- **Paths inside a skill** (references/, scripts/) resolve against the folder of its SKILL.md.
- **Headless runs skip** every skill's "Initial Response" and every reply-and-wait step. The brief is the question; continue.

## Time

When time runs short, cut scope (fewer parts, states or viewports), never steps: the static checks and the Report run in every run. A PARTIAL result carries one reason: time, gate-open, decision or scope.

## Craft floor

Every part meets this floor. Precedence, highest first: DESIGN.md, the brief, the surface file, this floor, then a routed skill's values where the floor is silent. Inside an illustration stage, its surface file decides window chrome, placeholders, colors and data.

- **Let the UI explain itself.** Add text only for information the UI cannot show. A subtitle that restates its heading, a "This page shows..." intro and a filler description slot each fail. A heading carries a description only when the description adds such information.
- **Wrap before truncating.** Titles, money and metric labels wrap or stay whole. Button and other control labels stay on one line. Truncate only in a cell whose width the design fixes (a table cell, a list row), and keep the full text reachable.
- **One card system per screen**: one radius, border, padding and shadow set for every card.
- **Height from content.** A block is as tall as its content plus its padding; `min-height` with vertical centering is for a full-viewport hero only. Empty bands between blocks within one surface: ≤64px app/data, ≤128px marketing. Stacked section paddings may total ~192px on marketing pages; >256px is dead air anywhere. Pull the next block up or give the band content.
- **Tracking floor -0.03em** on every surface; `tracking-tighter` fails. Body text keeps 0.

| Reflex | Build instead |
|---|---|
| Purple, violet or indigo to pink gradients, gradient text, blurred gradient orbs | One flat committed surface, real media, or a tonal step from your own scale |
| Glass, glow or blur on static surfaces | Named elevation (tint + shadow); glass only on overlays with a readable fallback |
| Centered hero + identical card grid; 3-4 equal big-number cards; colored boxes or icon grids as the hero visual | A content-driven composition: an asymmetric anchor with supporting cells, or one prominent metric with context |
| Fake proof: "Trusted by 10,000+", logo marquees, "John Doe", "Acme Corp", round metrics (99.99%), fake terminal, browser or mac-window chrome | Real customers, real numbers, the real product surface, or no section |
| Colored left-border stripes on cards, callouts, schedule items, alerts | One cue: a tinted surface, or a leading dot, chip or time column (prose blockquotes pass) |
| Stock stack: chroma-0 library neutrals, `--radius` 0.5-0.625rem, Inter or Geist as the only face | Owned tokens: change neutral hue, radius and type in the token layer before composing |
| Dead controls: `href="#"`, empty onClick, toggles that do not persist | The real behavior, or no control |
| Pulse or ping on CTAs; one fade-in-up on every section | Motion that shows feedback, state or a spatial relation, bounded to its role |
| Template copy: "Seamlessly", "Effortlessly", "Streamline", "Unlock", "It's not just X, it's Y", "Welcome to our platform" | The concrete claim: what the product does, for whom, in specific verbs |

A context-sensitive treatment (warm neutrals, texture, large radii, uppercase micro-labels, dark sections) passes when it carries state, hierarchy, information or brand meaning and stays bounded to a named role. Two or more of these together are a tell: eyebrows on several sections, numbered markers outside a real sequence, radius 24px or more outside a declared soft direction, cards nested in cards, identical icon-heading-line cells, a new background color per section.

## Design grilling (attended)

The owner decides; you find the facts and build the prototypes. Headless runs take step 1 alone, reading the facts themselves, then go to the build; an open decision there follows "Open parts".

1. **Gather facts.** Read the brief and every file it names; DESIGN.md anywhere in the repo (`rg --files -g DESIGN.md`), docs/design/ and UX or UI specs; the token layer and the component layer; the two nearest sibling screens and the gallery route, if one exists. **No DESIGN.md:** a design-builder stops here with the DECISION NEEDED block of "Open parts", Q1 asking for the direction, and changes no file; the design agent fires its Product trigger row for a missing DESIGN.md after this step. Send each fact you cannot read to a child: scout for the existing code, researcher for reference products, competitors and domain data. When the part changes an existing screen and a browser is allowed, take the intake screenshots now, before the first edit: step 1 of "Before and after" in the Verify row's "## Live checks". Done when the draft lists the sources read and each child's question, the intake shots exist in before/ or the draft reads `before-and-after: N-A — <reason>`, and no project file has changed.
**Design agent, attended:** after Gather facts, continue with steps 2-5 in [direction.md](direction.md) to map the tree, run rounds and approve DESIGN.md. Builders take step 1 only.

## Bottom-up build

1. **Order the parts.** List the parts DESIGN.md (or the brief) names, by level: primitives, then components, then screens. A part is **decided** when every decision it needs is closed, else **open**. Done when the draft lists each part with its level, decided or open, and the parts it uses.
2. **Send or take.** The design agent sends each decided part whose lower-level parts passed Verify to a design-builder, with the DESIGN.md path and the part's name; independent parts go in parallel. A design-builder builds the parts in its brief. Done when every decided part is sent or built, and every open part is in OPEN or a DECISION NEEDED block.
3. **Build a part.** Load the fired triggers of the part's level and the Any rows. Implement within DESIGN.md, the surface file and the floor, with the project's tokens and components. Before renaming a component or prop, find every use with `rg -n -w`. Run the typecheck (the project script, or `tsc --noEmit`). Done when the typecheck passes and every fired trigger in LOADED is read or `(missing)`; a fired trigger left `(not run: <reason>)` keeps the part open and the RESULT PARTIAL.
4. **Craft passes.** Run each of your pass rows of the part's level (a component group: the Screen and the Component rows), one skill per pass, as a lens on the part. Name each PASSES entry by its skill, not its concern. Only that skill's own file covers its pass, including a reference file its row routes to; another skill's file does not. For example, design-taste-frontend's house rules do not cover laws-of-ux, state-machine, break-ui or a better-* pass. Done when every pass of the level has a skill-named result in PASSES: `applied: <what changed>` with that skill's own text returned in a tool result, or `n/a: <observable fact>` ("no motion in the part", "no strings changed"). A pass whose installed skill you did not read reads `not run: <reason>`: it keeps the part open and the RESULT PARTIAL. A pass that loads and changes nothing reads `applied: no change, <why>`.
5. **Verify the part** (next section). Done when the part passed Verify; only then does a higher level use it.
6. **Screen review (design agent).** After a screen passes Verify, run the design agent's Screen passes. A motion pass becomes a round: the owner picks proposals, and builders apply them with the Primitive motion pass. Done when every design-agent Screen pass has a result in PASSES; a `not run` pass keeps the screen open and the RESULT PARTIAL.

**Open parts.** A builder never decides an open part, and there is no self-picked direction. Build the decided parts, then stop on the open part with this block in the report; the parent asks the owner.

```
DECISION NEEDED
Q1: <question>
- <label> | value: <machine-value> | <one-line consequence>
- <label> | value: <machine-value> | <one-line consequence>
RECOMMEND: <machine-value> - <reason>
```

## Verify

Run each Verify row for the part. The static checks need no browser and run on every part. Record the scanner exit and one `Gate <n>: PASS | FAIL | N-A — <evidence or reason>` line per Gate 1-11 in VERIFY; list each failure with file, line and fix. The live checks run when the brief allows a browser; take every screenshot with the Chrome engine. Read each screenshot against DESIGN.md and the floor: lockup alignment (icon and text, label and value), spacing rhythm, hierarchy, every visible sentence. Delete each sentence that restates what the UI shows; fix, then re-shoot.

Harness pages (pickers, state switchers, scenario pages): attended, remove them on the owner's word; headless, remove them before the report. A worst-case data fixture stays as the component's regression data.

Done when VERIFY holds the scanner exit, the other static checks' exit codes, and one PASS, FAIL or N-A line for each Gate 1-11, with no unresolved failure; the live checks ran or the draft quotes the brief line that rules out a browser, and every screenshot was read after the last fix. The repair-attempt limit in your inherited rules is the ceiling.

## Report

Fill the draft in this format. LOADED and PASSES take one entry per line, under the field name; the template shows every form an entry can take. Write `LOADED: none fired` when no trigger fired and no pass skill is missing. Stop every process you started; confirm its child processes and listening ports are gone. Your final message is the report’s full field block (RESULT through ARTIFACT), copied from the report file, even when the brief asks only for a RESULT line; prose may follow.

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

Done when every field holds a value and no process you started is still running.

## Routing table

Each skill has one row per level. **Pass** rows run on every part of their level (Craft passes); **trigger** rows fire on their condition. Notes name the sections to read; an empty cell means the whole SKILL.md. An optional row loads only when its skill is installed. Install commands: [skills.md](skills.md).

| Level | Pass or trigger | Skill | Agent | Notes |
|---|---|---|---|---|
| Product | Pass: which overall look? | design-taste-frontend | design | Public page: "4. The run", step 4 deals the round's options; the sections to read are in its surface file. App screen: `n/a: app screen`; the installed skill has no app draw. The Design Decision Gate and the recipes of the app-screen surface decide the look |
| Product | Pass: reference products, competitors, domain data | researcher (child agent) | design | Spawn it; it returns facts, never decisions |
| Product | Pass: how was a site the owner names built? | explain-interface | design | n/a when the owner names no site |
| Product | Trigger: the project has no DESIGN.md (create), or the brief calls its direction weak (improve) | design-md (optional) | design | After Gather facts; a builder never runs it. Follow the design-md skill’s command workflow, with the vault setup in [direction.md](direction.md). Improve writes `.design-md/improve.md`, so the existing DESIGN.md stays. When its reference styles do not fit the product, its DESIGN.md stays a draft and the Product row's option source for the surface leads the first round: on a public page the design-taste-frontend deal, on an app screen the open items of the Design Decision Gate. direction.md turns the output into the template |
| Screen, flow | Pass: house rules on a public page | design-taste-frontend | both | "House rules" at Build, then "5. Checklist" on the built page, with `node <skill>/scripts/copy-lint.mjs <page> --kind <kind>` from "4. The run", step 6. App screen: `n/a: app screen`; the installed skill has no app-screen rules. The Design Decision Gate and the recipes of the app-screen surface decide the look; no file holds the former KPI and table rules |
| Screen, flow | Pass: navigation, forms, multi-step flows, destructive actions | laws-of-ux | both |  |
| Screen, flow | Pass: shared edges and centre lines across the screen's containers | gridlines | both | On the rendered screen at 1440 and 390, before the report (builder) and before the owner sees a screenshot (design). Draw with `probe.js` or `audit.mjs`, fix paddings in the container, re-draw until every item sits within 1px of its line. No browser allowed: `n/a: <brief line>` |
| Screen, flow | Pass: what here should move? | find-animation-opportunities | design | After the screen passes Verify: a motion round; builders apply the picks |
| Screen, flow | Pass: a review across domains | better-interface | builder | On the built screen |
| Screen, flow | Trigger: a product illustration or demo on a page | stageshow | both | Through surfaces/illustration.md |
| Screen, flow | Trigger: a state model or logic question is open | prototype (optional) | design | LOGIC branch only |
| Screen, flow | Trigger: a Figma file or a design image is the source | build-design | builder | The file closes the decisions it shows; a value with no token is an open primitive decision. No Figma MCP: build from an exported image, else PARTIAL (scope) |
| Screen, flow | Trigger: the brief names a screen or component to recreate exactly | match | builder | Read the real source and measured values, then compare side by side; explain-interface and build-design keep their own rows |
| Screen, flow | Trigger: the owner asks to improve existing motion | improve-animations | design | An audit plus plans; builders run the plans |
| Screen, flow | Trigger: the owner says motion is too much or the app feels slow | remove-animations | design | Audit and removal plans only here, overriding its edit step; builders apply the cuts with the animate pass |
| Component | Pass: structure, density, emphasis, type or voice, while the form is open | variant | design | In a round, the variants go into the round's prototype file; n/a once the form is decided |
| Component | Pass: motion or interaction feel, while it is open | emil-prototype | design | n/a once the feel is decided |
| Component | Pass: custom controls, dialogs, focus, keyboard | better-accessibility | builder |  |
| Component | Pass: labels, errors, empty states, confirmations | better-writing | builder |  |
| Component | Pass: states, one at a time | state-machine | both |  |
| Component | Pass: renders data: worst-case fixtures and fixes | break-ui | builder | Headless: its "<component> + fix" form |
| Component | Pass: changed motion code | review-animations | builder |  |
| Component | Pass: the part changed existing UI | interface-review | builder | Review your own diff for regressions before the report |
| Component | Trigger: every scenario on one page, for one look | break | design |  |
| Component | Trigger: toasts with sonner | ask-sonner | builder | A coss project uses the coss toast instead |
| Component | Trigger: the project uses shadcn (components.json) | shadcn (optional) | builder |  |
| Component | Trigger: the project uses coss or Base UI | coss (optional) | builder |  |
| Component | Trigger: a new UI library is needed | pick-ui-library | design | The pick goes to the owner |
| Component | Trigger: a custom control or dialog ships | keyboard | builder | Walk the running page with keys: reach and operation, then focus return after a dialog closes; better-accessibility stays the pass |
| Primitive | Pass: palette, semantic tokens, contrast, dark mode | better-colors | builder |  |
| Primitive | Pass: type scale, font loading, wrapping | better-typography | builder |  |
| Primitive | Pass: spacing, grouping, responsive, RTL | better-layout | builder |  |
| Primitive | Pass: radius, shadow, border, icons | better-ui | builder | Its motion values (stagger, durations) yield to animate |
| Primitive | Pass: motion tokens and new animations | animate | builder |  |
| Primitive | Trigger: springs, gestures, drag, sheets | apple-design | builder |  |
| Primitive | Trigger: a motion feel call | emil-design-eng | builder |  |
| Primitive | Trigger: the work draws icons missing from the current set | icons | builder | Measure the existing set and show the new glyphs on one sheet |
| Any | Trigger: phone users | mobile-native | both |  |
| Any | Trigger: marketing copy | copywriting (optional) | both |  |
| Any | Trigger: the part needs a generated bitmap: photo, illustration, texture or mockup | imagegen | both | SVG, icons and code-drawn visuals stay in code. On a public page, the taste skill's photograph rules come first. No OPENAI_API_KEY: the asset is an open part (headless) or a question to the owner (attended) |
| Verify | Pass: every part | design-qa | both | "## Static checks" on every part; "## Live checks" on every part when a browser is allowed, its intake shots at Gather facts |
| Verify | Trigger: any browser step | agent-browser | both | Before the first browser command; its stub loads `agent-browser skills get core` |
| Verify | Trigger: the owner reports jank, or the part adds a gesture | frames | builder | Trace the interaction on a throttled CPU and prove the fix with a second trace |
