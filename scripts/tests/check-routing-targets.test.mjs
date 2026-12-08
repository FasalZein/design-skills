// Behavior tests for scripts/check-routing-targets.mjs. Run: node --test scripts/tests/
// Each case builds a temporary repository and a temporary skill folder, and runs the checker as verify.sh does (check 11b).
import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, mkdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const checker = join(dirname(fileURLToPath(import.meta.url)), "..", "check-routing-targets.mjs");

function tree(files) {
  const root = mkdtempSync(join(tmpdir(), "rt-check-"));
  for (const [path, text] of Object.entries(files)) {
    mkdirSync(dirname(join(root, path)), { recursive: true });
    writeFileSync(join(root, path), text);
  }
  return root;
}

const table = (rows) => `# Design workflow\n\n## Routing table\n\n| Level | Pass or trigger | Skill | Agent | Notes |\n|---|---|---|---|---|\n${rows.join("\n")}\n`;

// A taste skill with one reference, one script and three headings; a second skill with no files.
const skills = () => tree({
  "taste-kit/SKILL.md": "---\nname: taste-kit\n---\n# Taste\n## House rules\n## 4. The run\n",
  "taste-kit/references/cards.md": "# Cards\n## The card\n",
  "taste-kit/scripts/gate.mjs": "",
  "plain-skill/SKILL.md": "---\nname: plain-skill\n---\n# Plain\n",
});

function run(repo, roots, ...flags) {
  const r = spawnSync(process.execPath, [checker, repo, ...flags], { encoding: "utf8", env: { ...process.env, ROUTING_SKILL_ROOTS: roots } });
  return { status: r.status, out: r.stdout + r.stderr };
}

const surfaces = (extra = {}) => ({ "design-craft/surfaces/app-screen.md": "# Surface\n", ...extra });

test("every named file, script and section exists: exit 0 and an ok line", () => {
  const repo = tree({
    "design-craft/SKILL.md": table([`| Screen, flow | Pass: house rules | taste-kit | both | "House rules"; references/cards.md "The card"; run \`node <skill>/scripts/gate.mjs\` |`]),
    ...surfaces(),
  });
  const { status, out } = run(repo, skills());
  assert.equal(status, 0, out);
  assert.match(out, /^ok {3}taste-kit: 4 target\(s\)/m);
});

test("a missing reference file, script and section in a Notes cell each fail with the row's line", () => {
  const repo = tree({
    "design-craft/SKILL.md": table([`| Product | Pass: look | taste-kit | both | references/app-screens.md whole; "13. House rules for app screens"; \`node <skill>/scripts/lint.mjs\` and \`draw.mjs --app\` |`]),
    ...surfaces(),
  });
  const { status, out } = run(repo, skills());
  assert.equal(status, 1);
  assert.match(out, /SKILL\.md:7 \(Routing table\) names file references\/app-screens\.md/);
  assert.match(out, /names file scripts\/lint\.mjs/);
  assert.match(out, /names script draw\.mjs/);
  assert.match(out, /names section "13\. House rules for app screens"/);
});

test("surface file: a line naming the skill, and a table under a paragraph naming it, are both checked", () => {
  const repo = tree({
    "design-craft/SKILL.md": table(["| Product | Pass: look | taste-kit | both |  |"]),
    ...surfaces({
      "design-craft/surfaces/public-page.md": '# Surface\n\n## Sections\n\ntaste-kit owns the look. Read "House rules" first.\n\n| Section | When |\n|---|---|\n| "4. The run" | Build |\n| "7. Gate" | Verify |\n\n## Other\n\nThe word "modern" fails here, and no skill is named.\n',
    }),
  });
  const { status, out } = run(repo, skills());
  assert.equal(status, 1);
  assert.match(out, /public-page\.md:10 names section "7\. Gate"/);
  assert.doesNotMatch(out, /House rules"|4\. The run|modern/);
});

test("quoted text with a placeholder and markdown link targets are not targets", () => {
  const repo = tree({
    "design-craft/SKILL.md": table(['| Component | Pass: data | plain-skill | builder | Headless: its "<component> + fix" form; see [skills.md](skills.md) and [x](references/nope.md) |']),
    ...surfaces(),
  });
  assert.equal(run(repo, skills()).status, 0);
});

test("a skill installed nowhere is listed and passes; --strict fails it unless the row is optional", () => {
  const repo = tree({
    "design-craft/SKILL.md": table([
      '| Product | Pass: x | absent-skill | both | "Some section" |',
      "| Any | Trigger: y | absent-optional (optional) | both |  |",
    ]),
    ...surfaces(),
  });
  const loose = run(repo, skills());
  assert.equal(loose.status, 0, loose.out);
  assert.match(loose.out, /^not installed here: absent-skill, absent-optional \(optional\)$/m);
  const strict = run(repo, skills(), "--strict");
  assert.equal(strict.status, 1);
  assert.match(strict.out, /FAIL absent-skill: not installed here \(--strict\)/);
  assert.doesNotMatch(strict.out, /FAIL absent-optional/);
});

test("every root is tried: a skill only in the second root resolves", () => {
  const empty = tree({ "README.md": "" });
  const repo = tree({ "design-craft/SKILL.md": table(['| Product | Pass: x | taste-kit | both | "House rules" |']), ...surfaces() });
  const { status, out } = run(repo, `${empty}:${skills()}`);
  assert.equal(status, 0, out);
  assert.doesNotMatch(out, /not installed/);
});

test("a skill folder in the repository wins over an installed copy", () => {
  const repo = tree({
    "design-craft/SKILL.md": table(['| Verify | Pass: every part | taste-kit | both | "## Repo only" |']),
    "taste-kit/SKILL.md": "---\nname: taste-kit\n---\n## Repo only\n",
    ...surfaces(),
  });
  assert.equal(run(repo, skills()).status, 0);
});

test("no Routing table: exit 2", () => {
  const repo = tree({ "design-craft/SKILL.md": "# nothing\n", ...surfaces() });
  assert.equal(run(repo, skills()).status, 2);
});
