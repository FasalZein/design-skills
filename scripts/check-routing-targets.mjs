#!/usr/bin/env node
// Routing targets check: every file, script and section that the design-craft Routing table and the
// surface files name inside a skill must exist in that skill's folder on this machine.
// Usage: node scripts/check-routing-targets.mjs <repo-root> [--strict]
// Exit 0: every named target exists. Exit 1: a target is missing, or (with --strict) a routed skill
// that is not marked (optional) is installed in no skill folder. Exit 2: bad arguments or unreadable input.
//
// What counts as a target, in a Routing table Notes cell (bound to the row's skill) or in a surface file
// line (bound to the routed skills that line names, or to the skills its table's header row names):
//   - a path under references/, scripts/, assets/ or library/, with or without a leading <skill>/;
//   - a bare script name (name.mjs, .cjs, .js, .py, .sh), found anywhere in the skill folder;
//   - a double-quoted text without "<": a heading in some .md file of the skill ("## " prefixes are dropped).
// Markdown link targets are design-craft's own files and are not read.
// Skill folders, first hit wins: a skill folder of this repository, then ROUTING_SKILL_ROOTS (colon list),
// default ~/.pi/agent/skills, ~/.agents/skills, ~/.claude/skills, ~/.codex/skills.
// Surface lines bind only names that are not common English words (see WORD_NAMES).
import { readFileSync, readdirSync, existsSync, statSync, realpathSync } from "node:fs";
import { join, basename } from "node:path";
import { homedir } from "node:os";

export const WORD_NAMES = new Set(["prototype", "variant", "break", "animate", "match", "icons", "keyboard", "frames"]);

export function defaultRoots(home = homedir()) {
  return [".pi/agent/skills", ".agents/skills", ".claude/skills", ".codex/skills"].map((r) => join(home, r));
}

// Rows of the table under "## Routing table": { line, skill, optional, notes }.
export function routingRows(skillText) {
  const lines = skillText.split("\n");
  const start = lines.findIndex((l) => /^## Routing table\s*$/.test(l));
  if (start < 0) return [];
  const rows = [];
  for (let i = start + 1; i < lines.length && !/^## /.test(lines[i]); i++) {
    const l = lines[i];
    if (!l.startsWith("| ") || l.startsWith("| Level ") || /^\|\s*-/.test(l)) continue;
    const cells = l.split("|").slice(1, -1).map((c) => c.trim());
    if (cells.length < 5) continue;
    const skillCell = cells[2];
    if (skillCell.includes("(child agent)")) continue;
    rows.push({ line: i + 1, skill: skillCell.split(/\s+/)[0], optional: skillCell.includes("(optional)"), notes: cells.slice(4).join("|") });
  }
  return rows;
}

const stripLinks = (t) => t.replace(/\[([^\]]*)\]\([^)]*\)/g, "$1");

// Targets named in one piece of text: [{ kind: "path" | "script" | "section", value }].
export function targetsIn(text) {
  const t = stripLinks(text);
  const out = [];
  const seen = new Set();
  const add = (kind, value) => { const k = kind + ":" + value; if (!seen.has(k)) { seen.add(k); out.push({ kind, value }); } };
  for (const m of t.matchAll(/(?:<skill>\/)?((?:references|scripts|assets|library)\/[A-Za-z0-9._\/-]*[A-Za-z0-9_-])/g)) add("path", m[1]);
  for (const m of t.matchAll(/(^|[^A-Za-z0-9._\/-])([A-Za-z0-9_-]+\.(?:mjs|cjs|js|py|sh))(?![A-Za-z0-9])/g)) add("script", m[2]);
  for (const m of t.matchAll(/"([^"\n]+)"/g)) {
    if (m[1].includes("<")) continue;
    add("section", m[1].replace(/^#+\s*/, "").trim());
  }
  return out;
}

const nameRe = (name) => new RegExp("(^|[^A-Za-z0-9-])" + name.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + "([^A-Za-z0-9-]|$)");

// Surface file lines bound to skills: [{ line, skills, text }]. A table row that names no skill takes the
// skills its header row names; a header row that names none takes those of the paragraph just above the table.
export function surfaceUnits(text, names) {
  const bindable = names.filter((n) => !WORD_NAMES.has(n));
  const named = (l) => bindable.filter((n) => nameRe(n).test(stripLinks(l)));
  const lines = text.split("\n");
  const units = [];
  let header = [];
  let lastProse = [];
  for (let i = 0; i < lines.length; i++) {
    const l = lines[i];
    const isRow = l.startsWith("|");
    if (!isRow) { header = []; if (l.trim()) lastProse = /^#/.test(l) ? [] : named(l); }
    else if (/^\|\s*-/.test(l)) continue;
    else if (lines[i + 1] && /^\|\s*-/.test(lines[i + 1])) { header = named(l); if (!header.length) header = lastProse; }
    let skills = named(l);
    if (skills.length === 0 && isRow) skills = header;
    if (skills.length) units.push({ line: i + 1, skills, text: l });
  }
  return units;
}

function walk(dir, depth = 0, acc = []) {
  if (depth > 4) return acc;
  let entries;
  try { entries = readdirSync(dir, { withFileTypes: true }); } catch { return acc; }
  for (const e of entries) {
    if (e.name === "node_modules" || e.name.startsWith(".git")) continue;
    const p = join(dir, e.name);
    let isDir = e.isDirectory();
    if (e.isSymbolicLink()) { try { isDir = statSync(p).isDirectory(); } catch { continue; } }
    if (isDir) walk(p, depth + 1, acc); else acc.push(p);
  }
  return acc;
}

export function skillIndex(dir) {
  const files = walk(dir);
  const headings = new Set();
  for (const f of files.filter((f) => f.endsWith(".md"))) {
    for (const l of readFileSync(f, "utf8").split("\n")) {
      const m = l.match(/^#{1,6}\s+(.*?)\s*#*\s*$/);
      if (m) headings.add(m[1].trim());
    }
  }
  return { names: new Set(files.map((f) => basename(f))), headings };
}

export function missingTargets(index, targets) {
  return targets.filter(({ kind, value }) => {
    if (kind === "path") return !existsSync(join(index.dir, value));
    if (kind === "script") return !index.names.has(value);
    return !index.headings.has(value);
  });
}

export function resolveSkill(name, repoRoot, roots) {
  const local = join(repoRoot, name);
  if (existsSync(join(local, "SKILL.md")) && existsSync(join(repoRoot, "design-craft", "SKILL.md"))) return { dir: local, where: "this repository" };
  for (const r of roots) {
    const d = join(r, name);
    if (existsSync(join(d, "SKILL.md"))) return { dir: realpathSync(d), where: r };
  }
  return null;
}

export function check(repoRoot, { strict = false, roots = defaultRoots(), home = homedir() } = {}) {
  const tilde = (p) => (p.startsWith(home + "/") ? "~" + p.slice(home.length) : p);
  const place = (idx) => (idx.where === "this repository" ? `${basename(idx.dir)}/ (this repository)` : tilde(idx.dir));
  const skillPath = join(repoRoot, "design-craft", "SKILL.md");
  const rows = routingRows(readFileSync(skillPath, "utf8"));
  if (rows.length === 0) throw new Error("no Routing table rows in design-craft/SKILL.md");
  const names = [...new Set(rows.map((r) => r.skill))];
  const optional = new Set(rows.filter((r) => r.optional).map((r) => r.skill));
  // uses: skill -> [{ where, targets }]
  const uses = new Map(names.map((n) => [n, []]));
  for (const r of rows) uses.get(r.skill).push({ where: `design-craft/SKILL.md:${r.line} (Routing table)`, targets: targetsIn(r.notes) });
  const surfDir = join(repoRoot, "design-craft", "surfaces");
  for (const f of readdirSync(surfDir).filter((f) => f.endsWith(".md")).sort()) {
    for (const u of surfaceUnits(readFileSync(join(surfDir, f), "utf8"), names)) {
      const targets = targetsIn(u.text);
      if (targets.length === 0) continue;
      // A line that names several skills: a target passes when one of them holds it; it is reported under the first.
      uses.get(u.skills[0]).push({ where: `design-craft/surfaces/${f}:${u.line}`, targets, also: u.skills.slice(1) });
    }
  }
  const lines = [];
  let failures = 0;
  const notInstalled = [];
  const indexes = new Map();
  const indexOf = (n) => {
    if (!indexes.has(n)) { const s = resolveSkill(n, repoRoot, roots); indexes.set(n, s && { ...s, ...skillIndex(s.dir) }); }
    return indexes.get(n);
  };
  for (const n of names) {
    const idx = indexOf(n);
    const all = uses.get(n);
    const count = all.reduce((a, u) => a + u.targets.length, 0);
    if (!idx) {
      notInstalled.push(n);
      if (strict && !optional.has(n)) { failures++; lines.push(`FAIL ${n}: not installed here (--strict)`); }
      continue;
    }
    let bad = 0;
    for (const u of all) {
      let miss = missingTargets(idx, u.targets);
      for (const other of u.also || []) { const o = indexOf(other); if (o) miss = miss.filter((t) => missingTargets(o, [t]).length); }
      for (const t of miss) {
        bad++; failures++;
        const what = t.kind === "section" ? `section "${t.value}"` : t.kind === "script" ? `script ${t.value}` : `file ${t.value}`;
        lines.push(`FAIL ${n}: ${u.where} names ${what}; not in ${place(idx)}`);
      }
    }
    if (count && !bad) lines.push(`ok   ${n}: ${count} target(s) in ${place(idx)}`);
  }
  if (notInstalled.length) lines.push(`not installed here: ${notInstalled.map((n) => n + (optional.has(n) ? " (optional)" : "")).join(", ")}`);
  return { failures, lines };
}

if (import.meta.url === `file://${process.argv[1]}` || process.argv[1]?.endsWith("check-routing-targets.mjs")) {
  const args = process.argv.slice(2);
  const strict = args.includes("--strict");
  const root = args.find((a) => !a.startsWith("--"));
  if (!root) { console.error("usage: check-routing-targets.mjs <repo-root> [--strict]"); process.exit(2); }
  const roots = process.env.ROUTING_SKILL_ROOTS ? process.env.ROUTING_SKILL_ROOTS.split(":").filter(Boolean) : defaultRoots();
  let res;
  try { res = check(root, { strict, roots }); } catch (e) { console.error("check-routing-targets: " + e.message); process.exit(2); }
  for (const l of res.lines) console.log(l);
  process.exit(res.failures ? 1 : 0);
}
