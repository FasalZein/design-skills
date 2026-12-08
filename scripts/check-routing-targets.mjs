#!/usr/bin/env node
// Routing targets check: every file, script, section and step that the design-craft Routing table and the
// surface files name inside a skill must exist in that skill's folder on this machine.
// Usage: node scripts/check-routing-targets.mjs <repo-root> [--strict]
// Exit 0: every named target exists. Exit 1: a target is missing, a target-like text has no form the check
// reads, or (with --strict) a routed skill not marked (optional) is installed in no skill folder.
// Exit 2: bad arguments or unreadable input.
//
// Where it reads: a Routing table Notes cell, bound to the row's skill; a surface file block (a paragraph,
// a list or a table, up to the next blank line or heading), bound to the routed skills it names. A table
// that names none takes the skills of the block just above it.
// The forms it reads in a bound text (README "Verify" lists them for writers):
//   path     <skill>/<path>, or a relative path with a "/" that ends in a file extension or starts with a
//            skill folder (references/, scripts/, assets/, library/, templates/, bin/): a file in the skill folder.
//   file     a bare file name with an extension (.md .mjs .cjs .js .ts .py .sh .json .html .css): found
//            anywhere in the skill folder.
//   link     [text](<skill>/<path>): a path. A relative link to a design-craft file must resolve in design-craft.
//   section  a heading in double, single or curly quotes, or in backticks with its leading #: a heading of
//            the skill's SKILL.md, or of the .md file written just before it (references/cards.md "The card").
//            Headings inside code fences do not count.
//   step     a section followed by ", step N" (or "steps N-M"): a numbered item N inside that section.
// Not targets: design-craft's own files (they must exist in design-craft), project files (PROJECT_FILES,
// or a path starting with "." or src/), quoted text holding a "<placeholder>".
// Unclassified, and a failure: a link to anything else, "<skill>" without a path, an unquoted "section N"
// or "step N". Write such a target in one of the forms above.
// Skill folders, first hit wins: a skill folder of this repository, then ROUTING_SKILL_ROOTS (colon list),
// default ~/.pi/agent/skills, ~/.agents/skills, ~/.claude/skills, ~/.codex/skills.
// Surface blocks bind only names that are not common English words (WORD_NAMES).
import { readFileSync, readdirSync, existsSync, statSync, realpathSync } from "node:fs";
import { join, basename } from "node:path";
import { homedir } from "node:os";

export const WORD_NAMES = new Set(["prototype", "variant", "break", "animate", "match", "icons", "keyboard", "frames"]);
export const PROJECT_FILES = new Set(["DESIGN.md", "REHEARSAL.md", "components.json", "package.json", "index.html", "tsconfig.json"]);
const EXT = "(?:md|mjs|cjs|js|ts|py|sh|json|html|css)";
const SKILL_DIRS = "(?:references|scripts|assets|library|templates|bin)";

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

const isLocal = (p, localDir) => !!localDir && existsSync(join(localDir, p));
const isProject = (p) => PROJECT_FILES.has(p.replace(/^.*\//, "")) || /^\.|^src\//.test(p);

// Targets named in one bound text: { targets: [{ kind, value, file?, step? }], unclassified: [text], local: [path] }.
// localDir: the design-craft folder the text lives in; its own files are checked there.
export function targetsIn(text, localDir) {
  const targets = [], unclassified = [], local = [];
  const seen = new Set();
  const add = (t) => { const k = JSON.stringify(t); if (!seen.has(k)) { seen.add(k); targets.push(t); } };
  let t = text;
  t = t.replace(/\[([^\]]*)\]\(([^)\s]*)\)/g, (_, label, url) => {
    if (/^<skill>\//.test(url)) add({ kind: "path", value: url.slice(8) });
    else if (/^https?:/.test(url)) {}
    else if (/^[A-Za-z0-9._\/-]+(#[A-Za-z0-9-]+)?$/.test(url) && !url.startsWith("/")) local.push(url.replace(/#.*/, ""));
    else unclassified.push("[" + label + "](" + url + ")");
    return " " + label + " ";
  });
  const sectionRe = /(?:(\S+\.md)\s+)?(?:"([^"\n]+)"|“([^”\n]+)”|‘([^’\n]+)’|(?<=^|[\s(])'([^'\n]+)'(?=[\s,.;:)]|$)|`(#+\s[^`\n]+)`)(\s*,?\s*steps?\s+(\d+)(?:\s*(?:-|–|and|to)\s*(\d+))?)?/g;
  t = t.replace(sectionRe, (m, file, d, c, cs, s, b, stepPart, s1, s2) => {
    const raw = d ?? c ?? cs ?? s ?? b;
    if (raw.includes("<")) return " ";
    const value = raw.replace(/^#+\s*/, "").trim();
    const sec = { kind: "section", value };
    if (file && !isProject(file)) sec.file = file.replace(/^<skill>\//, "");
    add(sec);
    if (s1) for (let n = +s1; n <= +(s2 || s1); n++) add({ kind: "step", value, file: sec.file, step: n });
    return file ? " " + file + " " : " ";
  });
  t = t.replace(/`([^`\n]*)`/g, " $1 ");
  t = t.replace(/<skill>\/([A-Za-z0-9._\/-]*[A-Za-z0-9_-])/g, (_, p) => { add({ kind: "path", value: p }); return " "; });
  if (/<skill>/.test(t)) unclassified.push("<skill> without a path");
  const pathRe = new RegExp("(?<![A-Za-z0-9._/<-])((?:[A-Za-z0-9_.-]+/)+[A-Za-z0-9_.-]*[A-Za-z0-9_-])", "g");
  t = t.replace(pathRe, (m, p) => {
    const looksFile = new RegExp("\\." + EXT + "$").test(p) || new RegExp("^" + SKILL_DIRS + "/").test(p);
    if (!looksFile) return m;
    if (isProject(p)) return " ";
    if (isLocal(p, localDir)) { local.push(p); return " "; }
    add({ kind: "path", value: p });
    return " ";
  });
  const fileRe = new RegExp("(?<![A-Za-z0-9._/-])([A-Za-z0-9_][A-Za-z0-9_.-]*\\." + EXT + ")(?![A-Za-z0-9])", "g");
  t = t.replace(fileRe, (m, f) => {
    if (isProject(f)) return " ";
    if (isLocal(f, localDir)) { local.push(f); return " "; }
    add({ kind: "file", value: f });
    return " ";
  });
  for (const m of t.matchAll(/\b(sections?|steps?)\s+\d+/gi)) unclassified.push(m[0]);
  return { targets, unclassified, local };
}

const nameRe = (name) => new RegExp("(^|[^A-Za-z0-9-])" + name.replace(/[.*+?^$\{\}()|[\]\\]/g, "\\$&") + "([^A-Za-z0-9-]|$)", "i");

// Surface blocks bound to skills: [{ line, skills, text }], one unit per line of a bound block.
export function surfaceUnits(text, names) {
  const bindable = names.filter((n) => !WORD_NAMES.has(n));
  const named = (s) => bindable.filter((n) => nameRe(n).test(s.replace(/\]\([^)]*\)/g, "]")));
  const lines = text.split("\n");
  const blocks = [];
  let cur = null, inFence = false;
  for (let i = 0; i < lines.length; i++) {
    const l = lines[i];
    if (/^```/.test(l)) { inFence = !inFence; cur = null; continue; }
    if (inFence || !l.trim() || /^#/.test(l)) { cur = null; continue; }
    const isTable = l.startsWith("|");
    if (!cur || cur.table !== isTable) { cur = { table: isTable, lines: [] }; blocks.push(cur); }
    cur.lines.push({ n: i + 1, text: l });
  }
  const units = [];
  let prev = [];
  for (const b of blocks) {
    let skills = named(b.lines.map((x) => x.text).join("\n"));
    if (!skills.length && b.table) skills = prev;
    for (const x of b.lines) if (skills.length && !/^\|\s*-/.test(x.text)) units.push({ line: x.n, skills, text: x.text });
    prev = skills;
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

// Headings of one .md file outside code fences: [{ text, level, body: [lines] }].
export function headingsOf(md) {
  const out = [];
  let inFence = false;
  for (const l of md.split("\n")) {
    if (/^\s*```/.test(l)) { inFence = !inFence; }
    const m = !inFence && l.match(/^(#{1,6})\s+(.*?)\s*#*\s*$/);
    if (m) {
      const h = { text: m[2].trim(), level: m[1].length, body: [] };
      for (const o of out) if (!o.closed && o.level >= h.level) o.closed = true;
      out.push(h);
    } else for (const o of out) if (!o.closed) o.body.push(l);
  }
  return out;
}

export function skillIndex(dir) {
  return { names: new Set(walk(dir).map((f) => basename(f))), dir };
}

export function missingTargets(index, targets) {
  const cache = new Map();
  const heads = (file) => {
    if (!cache.has(file)) { const p = join(index.dir, file); cache.set(file, existsSync(p) ? headingsOf(readFileSync(p, "utf8")) : null); }
    return cache.get(file);
  };
  return targets.filter((t) => {
    if (t.kind === "path") return !existsSync(join(index.dir, t.value));
    if (t.kind === "file") return !index.names.has(t.value);
    const h = heads(t.file || "SKILL.md");
    if (!h) return true;
    const sec = h.filter((x) => x.text === t.value);
    if (t.kind === "section") return sec.length === 0;
    return !sec.some((x) => x.body.some((l) => new RegExp("^\\s*" + t.step + "\\.\\s").test(l)));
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

const describe = (t) => t.kind === "step" ? "step " + t.step + ' of section "' + t.value + '"' + (t.file ? " in " + t.file : "")
  : t.kind === "section" ? 'section "' + t.value + '"' + (t.file ? " in " + t.file : "")
  : t.kind === "file" ? "file " + t.value : "path " + t.value;

export function check(repoRoot, { strict = false, roots = defaultRoots(), home = homedir() } = {}) {
  const tilde = (p) => (p.startsWith(home + "/") ? "~" + p.slice(home.length) : p);
  const place = (idx) => (idx.where === "this repository" ? basename(idx.dir) + "/ (this repository)" : tilde(idx.dir));
  const dc = join(repoRoot, "design-craft");
  const rows = routingRows(readFileSync(join(dc, "SKILL.md"), "utf8"));
  if (rows.length === 0) throw new Error("no Routing table rows in design-craft/SKILL.md");
  const names = [...new Set(rows.map((r) => r.skill))];
  const optional = new Set(rows.filter((r) => r.optional).map((r) => r.skill));
  const uses = new Map(names.map((n) => [n, []]));
  const lines = [];
  let failures = 0;
  const record = (where, dir, found) => {
    for (const u of found.unclassified) { failures++; lines.push("FAIL " + where + ": cannot classify " + JSON.stringify(u) + "; write it in a form scripts/check-routing-targets.mjs reads"); }
    for (const p of found.local) if (!existsSync(join(dir, p))) { failures++; lines.push("FAIL " + where + ": design-craft file " + p + " does not exist"); }
  };
  for (const r of rows) {
    const where = "design-craft/SKILL.md:" + r.line + " (Routing table)";
    const found = targetsIn(r.notes, dc);
    record(where, dc, found);
    uses.get(r.skill).push({ where, targets: found.targets, also: [] });
  }
  const surfDir = join(dc, "surfaces");
  for (const f of readdirSync(surfDir).filter((f) => f.endsWith(".md")).sort()) {
    for (const u of surfaceUnits(readFileSync(join(surfDir, f), "utf8"), names)) {
      const where = "design-craft/surfaces/" + f + ":" + u.line;
      const found = targetsIn(u.text, surfDir);
      record(where, surfDir, found);
      if (found.targets.length) uses.get(u.skills[0]).push({ where, targets: found.targets, also: u.skills.slice(1) });
    }
  }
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
      if (strict && !optional.has(n)) { failures++; lines.push("FAIL " + n + ": not installed here (--strict)"); }
      continue;
    }
    let bad = 0;
    for (const u of all) {
      let miss = missingTargets(idx, u.targets);
      for (const other of u.also) { const o = indexOf(other); if (o) miss = miss.filter((t) => missingTargets(o, [t]).length); }
      for (const t of miss) { bad++; failures++; lines.push("FAIL " + n + ": " + u.where + " names " + describe(t) + "; not in " + place(idx)); }
    }
    if (count && !bad) lines.push("ok   " + n + ": " + count + " target(s) in " + place(idx));
  }
  if (notInstalled.length) lines.push("not installed here: " + notInstalled.map((n) => n + (optional.has(n) ? " (optional)" : "")).join(", "));
  return { failures, lines };
}

if (process.argv[1]?.endsWith("check-routing-targets.mjs")) {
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
