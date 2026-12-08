#!/usr/bin/env bash
# Fixture tests for evals/retro/index.sh and compliance.sh. Expected values come from spec D22
# and the s2 review (F7, F9-F12), not from script output. Exit 0 = all pass.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
RETRO=$(dirname "$HERE")
FIX="$HERE/fixtures"
FAILS=0
ok() { echo "ok: $*"; }
no() { FAILS=$((FAILS+1)); echo "FAIL: $*"; }
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# Column of the row whose title is $1, by header name $2.
col() { awk -F'\t' -v t="$1" -v c="$2" 'NR==1{for(i=1;i<=NF;i++) h[$i]=i; next} $(h["title"])==t {print $(h[c])}' "$TSV"; }
expect() { local got; got=$(col "$1" "$2"); [ "$got" = "$3" ] && ok "$1 $2=$3" || no "$1 $2: want [$3] got [$got]"; }

# F11: relative OUT resolves against the caller's directory, not the sessions directory.
mkdir -p "$WORK/caller"
( cd "$WORK/caller" && PI_SESSIONS_DIR="$FIX/good" bash "$RETRO/index.sh" out/sessions.tsv >"$WORK/index.log" 2>&1 ); st=$?
TSV="$WORK/caller/out/sessions.tsv"
[ "$st" -eq 0 ] && ok "index on valid fixtures exits 0" || { no "index on valid fixtures exit $st"; cat "$WORK/index.log"; }
[ -f "$TSV" ] && ok "F11 relative OUT lands in the caller directory" || no "F11 relative OUT not at caller/out/sessions.tsv"
[ -e "$FIX/good/out" ] && { no "F11 relative OUT created inside the sessions directory"; rm -rf "$FIX/good/out"; }
[ -f "$TSV" ] || TSV=/dev/null

# F7: skill text counts independent of frontmatter field order; a named-section read counts;
# a failed read and a path in call arguments alone do not.
expect "f7 field order" skills_returned "interface-review"
expect "f7 field order" skill_count 1
expect "f7 section read" skills_returned "design-qa"
expect "f7 section read" skill_count 1
expect "f7 concatenated skills" skills_returned "design-craft,laws-of-ux"
# A heading list holds no section; a shell variable in the path names no skill.
expect "f7 heading list" skill_count 0

# F9: pass outcomes come from the report artifact; an unfilled template is not an outcome.
expect "f9 artifact report" passes_applied 1
expect "f9 artifact report" passes_na 1
expect "f9 artifact report" passes "better-writing -> applied: rewrote the empty state; state-machine -> n/a: the part has one state"
expect "f9 artifact report" result DONE
expect "f9 template copy" passes_applied 0
expect "f9 template copy" passes_na 0
expect "f9 template copy" result none

# F10: ask_user counts by tool-call name, direct and inside codemode; prose mentions do not count.
expect "f10 asks" asks 2

# F11: compliance resolves a relative TSV against the caller's directory.
( cd "$WORK/caller" && PI_SESSIONS_DIR="$FIX/good" bash "$RETRO/compliance.sh" 2026-11-03T05 out/sessions.tsv >"$WORK/comp.log" 2>&1 ); st=$?
# f9 claims better-writing without loading it: relative-path resolution succeeds, compliance fails.
[ "$st" -eq 1 ] && grep -qF 'pass=[better-writing]' "$WORK/comp.log" && grep -q '^== sessions since 2026-11-03T05: 7$' "$WORK/comp.log" && ok "F11 compliance reads a relative TSV" || { no "F11 compliance on relative TSV (exit $st)"; cat "$WORK/comp.log"; }

# F12: failures exit nonzero; a valid empty index exits 0.
PI_SESSIONS_DIR="$FIX/good" bash "$RETRO/compliance.sh" 2026-11-03T05 "$WORK/missing.tsv" >/dev/null 2>&1 && no "F12 compliance with a missing TSV exits 0" || ok "F12 compliance with a missing TSV exits nonzero"
PI_SESSIONS_DIR="$FIX/bad" bash "$RETRO/index.sh" "$WORK/bad.tsv" >/dev/null 2>&1 && no "F12 index with PARSE_FAIL exits 0" || ok "F12 index with PARSE_FAIL exits nonzero"
grep -q '^PARSE_FAIL' "$WORK/bad.tsv" 2>/dev/null && ok "F12 PARSE_FAIL row written" || no "F12 PARSE_FAIL row missing"
PI_SESSIONS_DIR="$FIX/bad" bash "$RETRO/compliance.sh" 2026-11-03T05 "$WORK/bad.tsv" >/dev/null 2>&1 && no "F12 compliance on a TSV with PARSE_FAIL exits 0" || ok "F12 compliance on a TSV with PARSE_FAIL exits nonzero"
PI_SESSIONS_DIR="$WORK/no-such-dir" bash "$RETRO/index.sh" "$WORK/x.tsv" >/dev/null 2>&1 && no "F12 index with a missing sessions dir exits 0" || ok "F12 index with a missing sessions dir exits nonzero"
PI_SESSIONS_DIR="$FIX/good" bash "$RETRO/index.sh" /dev/null/x.tsv >/dev/null 2>&1 && no "F12 index with an unwritable OUT exits 0" || ok "F12 index with an unwritable OUT exits nonzero"
mkdir -p "$WORK/empty"
PI_SESSIONS_DIR="$WORK/empty" bash "$RETRO/index.sh" "$WORK/empty.tsv" >/dev/null 2>&1 && ok "F12 valid empty index exits 0" || no "F12 valid empty index exits nonzero"
PI_SESSIONS_DIR="$WORK/empty" bash "$RETRO/compliance.sh" 2026-11-03T05 "$WORK/empty.tsv" >/dev/null 2>&1 && ok "F12 compliance on a valid empty index exits 0" || no "F12 compliance on a valid empty index exits nonzero"

# Every column of the README "What they count" contract, on fixtures/columns (hardener gate, 2026-11-03).
# c1 exercises each counted signal; c2 is a minimal run with a numeric timestamp entry; c3 is a worker session;
# c4 has no assistant turn; c7 is a single entry without title;
# c5 holds tool results that are no skill load (no heading, no description, a heading list, two skill paths,
# a "description:" line before an unfenced "name:" line, a frontmatter without name, a result without its call);
# c6 holds a 40-line frontmatter block.
COLS="$FIX/columns"
PI_SESSIONS_DIR="$COLS" bash "$RETRO/index.sh" "$WORK/cols.tsv" >"$WORK/cols.log" 2>&1 && ok "index on column fixtures exits 0" || { no "index on column fixtures"; cat "$WORK/cols.log"; }
grep -q '^index: 6 sessions -> ' "$WORK/cols.log" && ok "only design and design-builder sessions are indexed" || no "index session count: $(cat "$WORK/cols.log")"
TSV="$WORK/cols.tsv"
C1="c1 columns"   # the title's tab becomes a space
expect "$C1" start 2026-11-04T06:00
expect "$C1" agent design-builder
expect "$C1" model m/ref:high
expect "$C1" bytes "$(wc -c < "$COLS/c1-columns.jsonl" | tr -d ' ')"
expect "$C1" turns 11
expect "$C1" user_msgs 3
expect "$C1" peak_ctx 2010
expect "$C1" out_tok 39
expect "$C1" cost 0.58
expect "$C1" dur_min 42
expect "$C1" errors 2
expect "$C1" browser_cmds 3
expect "$C1" skills_returned "alpha,beta,gamma"
expect "$C1" skill_count 3
expect "$C1" asks 3
expect "$C1" passes_applied 2
expect "$C1" passes_na 1
expect "$C1" passes "copy -> applied: shorter labels; motion -> n/a: no animation; layout -> applied: tighter grid"
expect "$C1" result PARTIAL
expect "$C1" file ./c1-columns.jsonl
expect "c2 minimal" model m/ref
expect "c2 minimal" turns 1
expect "c2 minimal" peak_ctx 500
expect "c2 minimal" cost 0.25
expect "c2 minimal" dur_min 0
expect "c2 minimal" errors 0
expect "c2 minimal" skill_count 0
expect "c2 minimal" passes ""
expect "c2 minimal" result DONE
expect "c4 old" start 2026-11-02T09:00
expect "c4 old" agent design
expect "c4 old" model ""
expect "c4 old" turns 0
expect "c4 old" peak_ctx 0
expect "c4 old" out_tok 0
expect "c4 old" cost 0
expect "c4 old" dur_min 0
expect "c4 old" result none
expect "c5 not loaded" skills_returned ""
expect "c5 not loaded" skill_count 0
expect "c5 not loaded" out_tok 0
expect "c5 not loaded" peak_ctx 5
expect "c5 not loaded" result DONE
expect "c6 long frontmatter" skills_returned omega
expect "" start 2026-11-01T10:00
expect "" dur_min 0
expect "" result none

# README "What they count", fixtures/edges (retro index fixes, 2026-11-03): an entry with an empty change or fact
# is an unfilled entry, not an outcome; a frontmatter block counts at any length.
PI_SESSIONS_DIR="$FIX/edges" bash "$RETRO/index.sh" "$WORK/edges.tsv" >"$WORK/edges.log" 2>&1 && ok "index on edge fixtures exits 0" || { no "index on edge fixtures"; cat "$WORK/edges.log"; }
TSV="$WORK/edges.tsv"
expect "e1 empty pass" passes_applied 1
expect "e1 empty pass" passes_na 0
expect "e1 empty pass" passes "copy -> applied: shorter labels"
# h-opus-2-comp retro candidate 1: the first entry sits on the PASSES: line, and a change may hold < and > (HTML
# tags, arrows); only a placeholder that starts with "<" is unfilled.
expect "e3 passes on the PASSES line" passes_applied 2
expect "e3 passes on the PASSES line" passes_na 1
expect "e3 passes on the PASSES line" passes 'better-accessibility -> applied: the Day line is a <ul aria-label="Today"> with aria-busy while loading; break-ui -> applied: 1,234 rows -> no overflow at 375; review-animations -> n/a: no motion in either part'
# Parent decision after owner decision 31 (h-opus-3-docks "break-ui -> applied (+ fix):"): a qualifier between the
# status and the colon keeps the status; the entry is normalized, and a qualified entry with no change stays unfilled.
expect "e4 status qualifier" passes_applied 2
expect "e4 status qualifier" passes_na 1
expect "e4 status qualifier" passes "break-ui -> applied: slots past 16:00 are cut at the edge; review-animations -> n/a: the part has no animation; state-machine -> applied: one state prop"

# Spec D38: "not run: <reason>" is the third PASSES form; it is kept in the passes column and counts as neither
# applied nor n/a. An entry with no reason stays unfilled.
expect "e5 not run" passes_applied 1
expect "e5 not run" passes_na 1
expect "e5 not run" passes "better-writing -> applied: shorter labels; break-ui -> not run: time; review-animations -> n/a: no motion code"

# Spec D37 (retro 2026-12-08, F3): the design-craft Report template shows each PASSES form on its own line, so a copied
# template reads zero entries and a filled one reads one entry per line. Both reports are built from the template block
# in design-craft/SKILL.md, so a template edit that the parser cannot read fails here.
TPL=$(awk '/^## Report/{f=1} f&&/^```$/{n++; next} f&&n==1' "$(dirname "$(dirname "$RETRO")")/design-craft/SKILL.md")
grep -q '^PASSES:$' <<< "$TPL" && ok "template PASSES line holds no entry" || no "template PASSES line is not bare: $(grep '^PASSES' <<< "$TPL")"
grep -q '^PASSES:.*|' <<< "$TPL" && no "template PASSES line joins forms with a pipe" || ok "template PASSES forms are not joined by a pipe"
FILLED=$(sed -e 's/^<skill> -> applied: <change>$/better-writing -> applied: shorter labels/' -e 's/^<skill> -> n\/a: <observable fact>$/laws-of-ux -> n\/a: no navigation/' <<< "$TPL")
mkdir -p "$WORK/tpl"
for kind in template filled; do
  text=$TPL; [ "$kind" = filled ] && text=$FILLED
  jq -cn --arg t "d37 $kind" --arg x "$text" '
    {type:"custom",customType:"pi-subagents_launch_metadata",timestamp:"2026-12-08T10:00:00.000Z",data:{agent:"design-builder",model:"m/ref",title:$t}},
    {type:"message",timestamp:"2026-12-08T10:00:01.000Z",message:{role:"user",content:[{type:"text",text:"brief"}]}},
    {type:"message",timestamp:"2026-12-08T10:02:00.000Z",message:{role:"assistant",content:[{type:"text",text:$x}],usage:{input:5}}}' > "$WORK/tpl/d37-$kind.jsonl"
done
PI_SESSIONS_DIR="$WORK/tpl" bash "$RETRO/index.sh" "$WORK/tpl.tsv" >"$WORK/tpl.log" 2>&1 && ok "index on template reports exits 0" || { no "index on template reports"; cat "$WORK/tpl.log"; }
TSV="$WORK/tpl.tsv"
expect "d37 template" passes_applied 0
expect "d37 template" passes_na 0
expect "d37 filled" passes_applied 1
expect "d37 filled" passes_na 1
expect "d37 filled" passes "better-writing -> applied: shorter labels; laws-of-ux -> n/a: no navigation"
TSV="$WORK/edges.tsv"
expect "e2 60-line frontmatter" skills_returned psi
expect "e2 60-line frontmatter" skill_count 1
# A session whose only timestamp cannot be parsed is unreadable input: a PARSE_FAIL row and exit 1, not dur_min 0.
PI_SESSIONS_DIR="$FIX/bad-timestamp" bash "$RETRO/index.sh" "$WORK/badts.tsv" >/dev/null 2>&1 && no "index with one unparseable timestamp exits 0" || ok "index with one unparseable timestamp exits nonzero"
grep -q '^PARSE_FAIL	\./t1-one-bad-timestamp\.jsonl$' "$WORK/badts.tsv" 2>/dev/null && ok "one unparseable timestamp writes a PARSE_FAIL row" || no "one unparseable timestamp: no PARSE_FAIL row ($(tail -n +2 "$WORK/badts.tsv" 2>/dev/null))"
TSV="$WORK/cols.tsv"

# compliance: SINCE and agent filters, per-session checks, and the per agent+model summary.
awk -F'\t' -v OFS='\t' '{print} $20=="c2 minimal" {$2="worker"; print}' "$TSV" > "$WORK/cols-worker.tsv"
cmp_out() { # cmp_out name since; expected output on stdin
  local want; want=$(cat)
  local got; got=$(PI_SESSIONS_DIR="$COLS" bash "$RETRO/compliance.sh" "$2" "$WORK/cols-worker.tsv" 2>&1)
  [ "$got" = "$want" ] && ok "$1" || { no "$1"; diff <(printf '%s\n' "$want") <(printf '%s\n' "$got"); }
}
cmp_out "compliance per-session lines and summary" 2026-11-04T06 <<'EOF'
== sessions since 2026-11-04T06: 2
2026-11-04T06:00 design-builder m/ref scan=1 shots=1 chrome=1 plainAB=1 tsc=1 followups=2 asks=3 passes=2 applied/1 n/a returned=[alpha,beta,gamma] claimed=[ alpha, beta]
MISMATCH 2026-11-04T06:00 design-builder m/ref pass=[copy] applied without own skill text
MISMATCH 2026-11-04T06:00 design-builder m/ref pass=[layout] applied without own skill text
2026-11-04T06:30 design-builder m/ref scan=0 shots=0 chrome=0 plainAB=0 tsc=0 followups=0 asks=0 passes=0 applied/0 n/a returned=[-] claimed=[-]
== summary by agent and model (skills = skill texts returned in tool results)
design-builder m/ref: runs=2 cost=$0.83 peak_ctx_max=2010 skills_mean=1.5 zero_skill_runs=1 followups=2
EOF
cmp_out "compliance SINCE includes a session that starts at SINCE" 2026-11-04T06:30 <<'EOF'
== sessions since 2026-11-04T06:30: 1
2026-11-04T06:30 design-builder m/ref scan=0 shots=0 chrome=0 plainAB=0 tsc=0 followups=0 asks=0 passes=0 applied/0 n/a returned=[-] claimed=[-]
== summary by agent and model (skills = skill texts returned in tool results)
design-builder m/ref: runs=1 cost=$0.25 peak_ctx_max=500 skills_mean=0.0 zero_skill_runs=1 followups=0
EOF
# The first TSV line is the header, even when it reads like a design row.
tail -n +2 "$WORK/cols-worker.tsv" > "$WORK/cols-noheader.tsv"
PI_SESSIONS_DIR="$COLS" bash "$RETRO/compliance.sh" 2026-11-04T06 "$WORK/cols-noheader.tsv" 2>&1 | grep -q '^== sessions since 2026-11-04T06: 1$' && ok "compliance skips the TSV header line" || no "compliance header line read as a session"
# An unreadable session file exits 1, also when the TSV already holds a PARSE_FAIL row.
awk -F'\t' -v OFS='\t' 'NR==1 || $20=="c2 minimal" {if (NR>1) $21="./missing.jsonl"; print}' "$TSV" > "$WORK/cols-missing.tsv"
PI_SESSIONS_DIR="$COLS" bash "$RETRO/compliance.sh" 2026-11-04T06 "$WORK/cols-missing.tsv" >/dev/null 2>&1 && no "compliance with a missing session file exits 0" || ok "compliance with a missing session file exits nonzero"
{ cat "$WORK/cols-missing.tsv"; printf 'PARSE_FAIL\t./broken.jsonl\n'; } > "$WORK/cols-missing-pf.tsv"
PI_SESSIONS_DIR="$COLS" bash "$RETRO/compliance.sh" 2026-11-04T06 "$WORK/cols-missing-pf.tsv" >/dev/null 2>&1 && no "compliance with a PARSE_FAIL row and a missing session file exits 0" || ok "compliance with a PARSE_FAIL row and a missing session file exits nonzero"
# Input errors name their cause on stderr.
mkdir -p "$WORK/tsvdir"
PI_SESSIONS_DIR="$COLS" bash "$RETRO/compliance.sh" 2026-11-04T06 "$WORK/tsvdir" 2>&1 >/dev/null | grep -q "^compliance: cannot read $WORK/tsvdir$" && ok "compliance rejects a TSV path that is a folder" || no "compliance accepted a folder as TSV"
PI_SESSIONS_DIR="$WORK/no-such-dir" bash "$RETRO/compliance.sh" 2026-11-04T06 "$TSV" >/dev/null 2>&1 && no "compliance with a missing sessions dir exits 0" || ok "compliance with a missing sessions dir exits nonzero"
PI_SESSIONS_DIR="$FIX/bad" bash "$RETRO/index.sh" "$WORK/bad2.tsv" 2>&1 >/dev/null | grep -q '^index: 1 PARSE_FAIL row(s)$' && ok "index names the PARSE_FAIL count" || no "index PARSE_FAIL message"
mkdir -p "$WORK/ro" && chmod 555 "$WORK/ro"
PI_SESSIONS_DIR="$COLS" bash "$RETRO/index.sh" "$WORK/ro/x.tsv" 2>&1 >/dev/null | grep -q "^index: cannot write $WORK/ro/x.tsv$" && ok "index reports an unwritable OUT" || no "index unwritable OUT message"
chmod 755 "$WORK/ro"
mkdir -p "$WORK/unread" && cp "$COLS/c2-minimal.jsonl" "$WORK/unread/" && printf '{}\n' > "$WORK/unread/locked.jsonl" && chmod 000 "$WORK/unread/locked.jsonl"
PI_SESSIONS_DIR="$WORK/unread" bash "$RETRO/index.sh" "$WORK/unread.tsv" 2>&1 >/dev/null | grep -q '^index: session search failed in ' && ok "index fails on an unreadable session file" || no "index ignored an unreadable session file"
chmod 644 "$WORK/unread/locked.jsonl"

# A skill's reference file counts as a load of that skill when the returned text matches the file on disk
# (owner decision 22, 2026-11-03); the path in call arguments alone still never counts (D22).
mkdir -p "$WORK/refs"
for f in "$FIX"/refs/*.jsonl; do sed "s|__REFS__|$FIX/refs-skills|g" "$f" > "$WORK/refs/$(basename "$f")"; done
PI_SESSIONS_DIR="$WORK/refs" bash "$RETRO/index.sh" "$WORK/refs.tsv" >"$WORK/refs.log" 2>&1 && ok "index on reference fixtures exits 0" || { no "index on reference fixtures"; cat "$WORK/refs.log"; }
TSV="$WORK/refs.tsv"
expect "r1 reference read" skills_returned demo-taste
expect "r1 reference read" skill_count 1
expect "r3 partial reference read" skills_returned demo-taste
# A failed read, text that is not the file's, a missing file, and a references/ folder outside a skills/ folder.
expect "r2 reference not loaded" skills_returned ""
expect "r2 reference not loaded" skill_count 0

# D35: multiline fields, bullet entries, and one mismatch per unsupported applied pass.
PI_SESSIONS_DIR="$FIX/compliance" bash "$RETRO/index.sh" "$WORK/compliance.tsv" >/dev/null 2>&1
PI_SESSIONS_DIR="$FIX/compliance" bash "$RETRO/compliance.sh" 2026-11-06 "$WORK/compliance.tsv" >"$WORK/mismatch.log" 2>&1; st=$?
[ "$st" -eq 1 ] && ok "D35 applied without own skill text exits 1" || no "D35 unsupported applied passes exit $st"
[ "$(grep -c '^MISMATCH ' "$WORK/mismatch.log")" -eq 2 ] && ok "D35 one mismatch per unsupported entry" || no "D35 mismatch count"
grep -qF 'pass=[laws-of-ux]' "$WORK/mismatch.log" && grep -qF 'pass=[States]' "$WORK/mismatch.log" && ok "D35 skill and concern names both checked" || no "D35 missing skill or concern mismatch"
grep -qF 'claimed=[- states -> state-machine; - look -> demo-taste]' "$WORK/mismatch.log" && ok "D35 LOADED block on its own line" || no "D35 multiline LOADED lost"

# A frozen report recovers a codemode-written report; a matching reference read covers only its own skill.
for f in "$WORK"/refs/*.jsonl; do
  printf 'RESULT: DONE\nLOADED:\n- look -> demo-taste\nPASSES:\n- demo-taste -> applied: tuned the layout\n- state-machine -> n/a: one state\nVERIFY: scanner exit 0\n' > "${f%.jsonl}.report.md"
done
PI_SESSIONS_DIR="$WORK/refs" bash "$RETRO/compliance.sh" 2026-11-03 "$WORK/refs.tsv" >"$WORK/refs-comp.log" 2>&1; st=$?
[ "$st" -eq 1 ] && [ "$(grep -c '^MISMATCH ' "$WORK/refs-comp.log")" -eq 1 ] && ok "D35 reference text covers its own pass; failed reference read does not" || no "D35 reference evidence mismatch"
# Keep only the two sessions whose reference text came back, to prove the success exit too.
awk -F'\t' 'NR==1 || $14==1' "$WORK/refs.tsv" > "$WORK/refs-ok.tsv"
PI_SESSIONS_DIR="$WORK/refs" bash "$RETRO/compliance.sh" 2026-11-03 "$WORK/refs-ok.tsv" >"$WORK/refs-ok.log" 2>&1 && ok "D35 evidenced applied and n/a passes exit 0" || no "D35 evidenced passes rejected"
grep -q 'passes=1 applied/1 n/a' "$WORK/refs-ok.log" && ok "D35 frozen report supplies PASSES" || no "D35 frozen report not read"

# design-routing spec Part 3 "The skill's text was returned" (slice 3): an owner /skill:name custom message, an injected
# <skill name> block closed by a </skill> line, and JSON-escaped text in a tool result count; an unclosed block and an
# error result do not. Part 6 row 1: skill_context names the skill folder of a <skill_dir> in a successful tool
# result; skill_probes counts ls/find/wc/test calls on a skills folder (routing-options.md F3, F4).
mkdir -p "$WORK/s3"
meta() { jq -cn --arg t "$1" --arg a "${2:-design-builder}" '{type:"custom",customType:"pi-subagents_launch_metadata",timestamp:"2026-12-08T10:00:00.000Z",data:{agent:$a,model:"m/ref",title:$t,timeout:3600,timeoutWarnThreshold:"80%"}}'; }
user() { jq -cn --arg x "$1" --arg ts "${2:-2026-12-08T10:00:01.000Z}" '{type:"message",timestamp:$ts,message:{role:"user",content:[{type:"text",text:$x}]}}'; }
say() { jq -cn --arg x "$1" --arg ts "${2:-2026-12-08T10:10:00.000Z}" '{type:"message",timestamp:$ts,message:{role:"assistant",content:[{type:"text",text:$x}],usage:{input:5}}}'; }
call() { jq -cn --arg id "$1" --arg n "$2" --argjson a "$3" '{type:"message",timestamp:"2026-12-08T10:01:00.000Z",message:{role:"assistant",content:[{type:"toolCall",id:$id,name:$n,arguments:$a}],usage:{input:5}}}'; }
res() { jq -cn --arg id "$1" --arg x "$2" --argjson e "${3:-false}" '{type:"message",timestamp:"2026-12-08T10:01:01.000Z",message:{role:"toolResult",toolCallId:$id,isError:$e,content:[{type:"text",text:$x}]}}'; }
rec() { jq -cn --argjson d "$1" '{type:"custom",customType:"design-routing",timestamp:"2026-12-08T10:02:00.000Z",data:$d}'; }
{ meta "s1 owner skill"; user "brief"
  jq -cn '{type:"custom_message",customType:"skill",content:"<skill name=\"alpha\">body</skill>",display:true,details:{skills:[{name:"alpha",filePath:"/home/u/skills/alpha/SKILL.md"}]},timestamp:"2026-12-08T10:00:02.000Z"}'
  say $'RESULT: DONE\nPASSES:\nalpha -> applied: tighter grid'; } > "$WORK/s3/s1-owner.jsonl"
{ meta "s2 injected"; user $'<skill name="beta">\nReferences are relative to /home/u/skills/beta.\n# Beta\n</skill>\nbrief: the block <skill name="gamma"> is quoted, not injected'
  say $'RESULT: DONE\nPASSES:\nbeta -> applied: shorter labels'; } > "$WORK/s3/s2-injected.jsonl"
{ meta "s3 json escaped"; user "brief"; call t1 codemode '{"code":"return [await tools.read({path:\"x\"})]"}'
  res t1 '["---\nname: delta\ndescription: a test skill\n---\n# Delta"]'; say "RESULT: DONE"; } > "$WORK/s3/s3-json.jsonl"
{ meta "s4 context"; user "brief"; call t1 read '{"path":"/home/u/skills/epsilon/SKILL.md"}'
  res t1 $'<skill_context>\n  <skill_dir>/home/u/.agents/skills/epsilon</skill_dir>\n</skill_context>\nbody'
  call t2 read '{"path":"/home/u/skills/zeta/SKILL.md"}'; res t2 $'<skill_context>\n  <skill_dir>/home/u/skills/zeta</skill_dir>\n</skill_context>' true
  call t3 bash '{"command":"ls /home/u/.pi/agent/skills/eta"}'; res t3 "x"
  call t4 bash '{"command":"wc -c /home/u/.agents/skills/eta/SKILL.md"}'; res t4 "x"
  call t5 bash '{"command":"cat /home/u/skills/eta/SKILL.md"}'; res t5 "x"; say "RESULT: DONE"; } > "$WORK/s3/s4-context.jsonl"
# Part 6 "Records": two fired rows, keyboard's text came back; one level, one trigger, one failure note; two claim
# notes, the first fixed (keyboard read and applied with its text), the second not (icons applied without text);
# two final facts name icons and laws-of-ux.
{ meta "s5 records"; user "brief"
  rec '{"kind":"fact","toolCallId":"t1","tool":"write","path":"/a/x.tsx","facts":{"traces":[{"level":"Component","skill":"keyboard"},{"level":"Primitive","skill":"icons"}]}}'
  rec '{"kind":"fact","toolCallId":"t2","tool":"write","path":"/a/r.md","facts":{"report":{"path":"/a/r.md","flagged":["keyboard"]}}}'
  rec '{"kind":"note","noteKind":"claim","key":"k1"}'
  rec '{"kind":"note","noteKind":"level","key":"k2"}'
  rec '{"kind":"note","noteKind":"trigger","key":"k3"}'
  rec '{"kind":"note","noteKind":"failure","key":"k4"}'
  call t3 read '{"path":"/home/u/skills/keyboard/SKILL.md"}'; res t3 $'---\nname: keyboard\ndescription: keys\n---\n# Keyboard'
  rec '{"kind":"fact","toolCallId":"t4","tool":"write","path":"/a/r.md","facts":{"report":{"path":"/a/r.md","flagged":["icons"]}}}'
  rec '{"kind":"note","noteKind":"claim","key":"k5"}'
  rec '{"kind":"fact","facts":{"final":{"flagged":["icons","laws-of-ux"]}}}'
  rec '{"kind":"fact","facts":{"final":{"flagged":["icons"]}}}'
  say $'RESULT: DONE\nPASSES:\nkeyboard -> applied: focus trap\nicons -> applied: one set'; } > "$WORK/s3/s5-records.jsonl"
# An opening line without its </skill> line is no injected block; an error result with frontmatter is no load
# (spec Part 3, P-E2); a SKILL.md folder that differs from the frontmatter name in the result names no skill.
{ meta "s6 unclosed block"; user $'<skill name="theta">\n# Theta, cut before its closing line'; say "RESULT: DONE"; } > "$WORK/s3/s6-unclosed.jsonl"
{ meta "s7 error result"; user "brief"; call t1 bash '{"command":"cat /home/u/skills/iota/SKILL.md && false"}'
  res t1 $'---\nname: iota\ndescription: a test skill\n---\n## Use\nbody\nexit code 1' true; say "RESULT: DONE"; } > "$WORK/s3/s7-error.jsonl"
{ meta "s8 folder name"; user "brief"; call t1 read '{"path":"/home/u/brand/folder-x/SKILL.md"}'
  res t1 $'---\nname: real-name\ndescription: a brand skill\n---\n## When\nuse it for pages'; say "RESULT: DONE"; } > "$WORK/s3/s8-folder.jsonl"
# Spec R8 in compliance: "break-ui (+ fix)" names break-ui; "alpha / kappa" names alpha and kappa.
{ meta "s9 pass names"; user "brief"; call t1 read '{"path":"/home/u/skills/break-ui/SKILL.md"}'
  res t1 $'---\nname: break-ui\ndescription: d\n---'; call t2 read '{"path":"/home/u/skills/alpha/SKILL.md"}'
  res t2 $'---\nname: alpha\ndescription: d\n---'
  say $'RESULT: DONE\nPASSES:\nbreak-ui (+ fix) -> applied: wrapped long names\nalpha / kappa -> applied: grid and copy'; } > "$WORK/s3/s9-names.jsonl"
# Closure review: a section read keeps its folder name when another skill's frontmatter comes after the heading
# (other output in the same result); s8 still drops the folder when the frontmatter before the heading names another.
{ meta "s10 section then frontmatter"; user "brief"; call t1 codemode '{"code":"await tools.read({path:\"/home/u/skills/alpha/SKILL.md\"})"}'
  res t1 $'## Grid\nuse an 8px grid\n---\nname: core\ndescription: browser guide\n---'; say "RESULT: DONE"; } > "$WORK/s3/s10-section.jsonl"
# Injected skills count for rows_loaded and claim_notes_fixed: lambda is only injected, fired, flagged and applied.
{ meta "s11 injected evidence"; user $'<skill name="lambda">\n# Lambda\n</skill>\nbrief'
  rec '{"kind":"fact","toolCallId":"t1","tool":"write","path":"/a/x.tsx","facts":{"traces":[{"level":"Component","skill":"lambda"}]}}'
  rec '{"kind":"fact","toolCallId":"t2","tool":"write","path":"/a/r.md","facts":{"report":{"path":"/a/r.md","flagged":["lambda"]}}}'
  rec '{"kind":"note","noteKind":"claim","key":"k1"}'
  say $'RESULT: DONE\nPASSES:\nlambda -> applied: focus order'; } > "$WORK/s3/s11-injected.jsonl"
# Spec R8 in index.sh: "lambda / mu" names mu too, so the claim note on mu is not fixed (mu text never came back).
{ meta "s12 joined entry"; user $'<skill name="lambda">\n# Lambda\n</skill>\nbrief'
  rec '{"kind":"fact","toolCallId":"t2","tool":"write","path":"/a/r.md","facts":{"report":{"path":"/a/r.md","flagged":["mu"]}}}'
  rec '{"kind":"note","noteKind":"claim","key":"k1"}'
  say $'RESULT: DONE\nPASSES:\nlambda / mu -> applied: grid and copy'; } > "$WORK/s3/s12-joined.jsonl"
PI_SESSIONS_DIR="$WORK/s3" bash "$RETRO/index.sh" "$WORK/s3.tsv" >"$WORK/s3.log" 2>&1 && ok "index on slice-3 fixtures exits 0" || { no "index on slice-3 fixtures"; cat "$WORK/s3.log"; }
TSV="$WORK/s3.tsv"
# Repair 1 (review of e9f75ea): owner and injected skills go to skills_injected; skills_returned stays tool results.
expect "s1 owner skill" skills_injected alpha
expect "s1 owner skill" skills_returned ""
expect "s1 owner skill" skill_count 0
expect "s2 injected" skills_injected beta
expect "s2 injected" skills_returned ""
expect "s6 unclosed block" skills_injected ""
expect "s7 error result" skills_returned ""
expect "s7 error result" skill_count 0
expect "s8 folder name" skills_returned real-name
expect "s10 section then frontmatter" skills_returned "alpha,core"
expect "s11 injected evidence" rows_loaded "Component:lambda"
expect "s11 injected evidence" claim_notes_fixed 1
expect "s12 joined entry" claim_notes_fixed 0
expect "s3 json escaped" skills_returned delta
expect "s4 context" skill_context epsilon
expect "s4 context" skills_returned ""
expect "s4 context" skill_probes 2
expect "s5 records" rows_fired "Component:keyboard;Primitive:icons"
expect "s5 records" rows_loaded "Component:keyboard"
expect "s5 records" routing_notes 2
expect "s5 records" claim_notes 2
expect "s5 records" claim_notes_fixed 1
expect "s5 records" final_only_claims 2
expect "s1 owner skill" routing_notes 0
expect "s1 owner skill" rows_fired ""
# compliance keeps index.sh's definition: owner and injected skills cover their applied passes (routing-options.md F8).
awk -F'\t' 'NR==1 || $20 ~ /^s[12] /' "$TSV" > "$WORK/s3-12.tsv"
PI_SESSIONS_DIR="$WORK/s3" bash "$RETRO/compliance.sh" 2026-12-08 "$WORK/s3-12.tsv" >"$WORK/s3-comp.log" 2>&1 && ! grep -q '^MISMATCH' "$WORK/s3-comp.log" && ok "compliance: owner and injected skills cover their passes" || { no "compliance on owner and injected skills"; cat "$WORK/s3-comp.log"; }
PI_SESSIONS_DIR="$WORK/s3" bash "$RETRO/compliance.sh" 2026-12-08 "$WORK/s3.tsv" >"$WORK/s3-comp2.log" 2>&1
grep -qF 'pass=[icons] applied without own skill text' "$WORK/s3-comp2.log" && ! grep -qF 'pass=[keyboard]' "$WORK/s3-comp2.log" && ok "compliance flags icons, not keyboard, in s5" || { no "compliance s5"; cat "$WORK/s3-comp2.log"; }
[ "$(grep -c '^MISMATCH .*pass=\[kappa\]' "$WORK/s3-comp2.log")" -eq 1 ] && ! grep -qF 'pass=[break-ui' "$WORK/s3-comp2.log" && ! grep -qF 'pass=[alpha' "$WORK/s3-comp2.log" && ok "compliance R8: break-ui (+ fix) is break-ui; alpha / kappa flags kappa only" || { no "compliance R8 names"; grep MISMATCH "$WORK/s3-comp2.log"; }

# clock.sh (spec Part 6 row 4, cut to one count by the owner decision of 2026-12-08): bounded design-builder runs whose
# report gives time as the reason (RESULT PARTIAL (time ...), or a LOADED/PASSES "not run" entry for time) although
# they ended before the interrupt (the harness wrap-up record, else 3600 s x 80% = 48 minutes of the last segment).
mkdir -p "$WORK/clock"
{ meta t1; user brief; say $'RESULT: PARTIAL (time)\nPASSES:\nbetter-writing -> applied: labels'; } > "$WORK/clock/t1-result.jsonl"
{ meta t2; user brief; say $'RESULT: DONE\nPASSES:\nbreak-ui -> not run: time'; } > "$WORK/clock/t2-passes.jsonl"
{ meta t3; user brief; say $'RESULT: DONE\nLOADED:\nlong lists -> break-ui (not run: time)\nVERIFY: ok'; } > "$WORK/clock/t3-loaded.jsonl"
# Names time but reached the interrupt: by the harness wrap-up prompt (t4), by the metadata clock at 50 minutes (t5).
{ meta t4; user brief; user "Time limit: the parent runtime interrupted your previous active operation at the warning threshold so the rest is for this report." 2026-12-08T10:09:00.000Z
  say $'RESULT: PARTIAL (time)'; } > "$WORK/clock/t4-wrapped.jsonl"
{ meta t5; user brief; say $'RESULT: PARTIAL (time)\nPASSES:\nbreak-ui -> not run: time' 2026-12-08T10:50:00.000Z; } > "$WORK/clock/t5-late.jsonl"
# Unbounded: no timeout in the launch metadata; neither counted nor in the total.
{ jq -cn '{type:"custom",customType:"pi-subagents_launch_metadata",timestamp:"2026-12-08T10:00:00.000Z",data:{agent:"design-builder",model:"m/ref",title:"t6"}}'
  user brief; say $'RESULT: PARTIAL (time)'; } > "$WORK/clock/t6-unbounded.jsonl"
# Time named outside the RESULT line and outside a not-run entry is no reason (t7). A resumed run: the last segment
# (5 minutes after the follow-up) is what the harness clock measured (t8).
{ meta t7; user brief; say $'RESULT: PARTIAL (scope)\nnote: the time limit was near\nPASSES:\nbreak-ui -> n/a: no time-based data'; } > "$WORK/clock/t7-scope.jsonl"
{ meta t8; user brief; user "go on" 2026-12-08T11:00:00.000Z; say $'RESULT: PARTIAL (time, decision)' 2026-12-08T11:05:00.000Z; } > "$WORK/clock/t8-resumed.jsonl"
# Closure review: a resume writes new launch metadata with a longer timeout (7200 s x 80% = 96 min); its segment
# ends at 60 min, before that interrupt (t10). A not-run entry only in the report file the ARTIFACT line names (t11).
{ meta t10; user brief
  jq -cn '{type:"custom",customType:"pi-subagents_launch_metadata",timestamp:"2026-12-08T11:00:00.000Z",data:{agent:"design-builder",model:"m/ref",title:"t10",timeout:7200,timeoutWarnThreshold:"80%"}}'
  user "go on" 2026-12-08T11:00:00.000Z; say $'RESULT: PARTIAL (time)' 2026-12-08T12:00:00.000Z; } > "$WORK/clock/t10-resume-timeout.jsonl"
{ meta t11; user brief; call w1 write '{"path":"/home/u/r.md","content":"RESULT: DONE\nPASSES:\nbreak-ui -> not run: time\n"}'
  say $'RESULT: DONE\nARTIFACT: /home/u/r.md'; } > "$WORK/clock/t11-artifact.jsonl"
{ meta t9 design; user brief; say "RESULT: PARTIAL (time)"; } > "$WORK/clock/t9-design.jsonl"
PI_SESSIONS_DIR="$WORK/clock" bash "$RETRO/index.sh" "$WORK/clock.tsv" >/dev/null 2>&1
PI_SESSIONS_DIR="$WORK/clock" bash "$RETRO/clock.sh" "$WORK/clock.tsv" >"$WORK/clock.log" 2>&1; st=$?
[ "$st" -eq 0 ] && ok "clock exits 0" || { no "clock exit $st"; cat "$WORK/clock.log"; }
grep -q '^time_stops_before_interrupt: 6 of 9 bounded design-builder runs$' "$WORK/clock.log" && ok "clock counts 6 of 9 (t1-t5, t7, t8, t10, t11 bounded)" || { no "clock count"; cat "$WORK/clock.log"; }
grep -q '^  by RESULT PARTIAL (time): 3; by a not-run entry for time: 3 ' "$WORK/clock.log" && ok "clock routes 3 and 3" || no "clock routes: $(grep 'by RESULT' "$WORK/clock.log")"
[ "$(grep '^TIME_STOP' "$WORK/clock.log" | awk -F'\t' '{print $4}' | sort | tr '\n' ' ')" = "./t1-result.jsonl ./t10-resume-timeout.jsonl ./t11-artifact.jsonl ./t2-passes.jsonl ./t3-loaded.jsonl ./t8-resumed.jsonl " ] && ok "clock names the counted runs" || { no "clock TIME_STOP lines"; grep TIME_STOP "$WORK/clock.log"; }
! grep -q 'guess\|loaded_time\|8min' "$WORK/clock.log" && ok "clock prints no removed measure" || no "clock still prints a removed measure"
PI_SESSIONS_DIR="$WORK/clock" bash "$RETRO/clock.sh" "$WORK/missing.tsv" >/dev/null 2>&1 && no "clock with a missing TSV exits 0" || ok "clock with a missing TSV exits nonzero"

# ui-edits.sh (spec Part 6 row 5, root-ui-work.md): a root edits a.tsx directly and b.css through codemode, with no
# design skill; its test file and a .ts file are no UI edit. A worker child edits c.vue after a call naming
# skills/design-qa. A design-builder child, launched after the root's ui-edit note, edits d.tsx with design-craft
# injected. A root under /tmp is a smoke test and is left out.
mkdir -p "$WORK/ui/p"
hdr() { jq -cn --arg c "$1" --arg p "$2" --arg ts "$3" '{type:"session",timestamp:$ts,cwd:$c} + (if $p == "" then {} else {parentSession:$p} end)'; }
R="$WORK/ui/p/2026-12-01T10-00-00-000Z_root.jsonl"
{ hdr /home/u/app "" 2026-12-01T10:00:00.000Z; call t1 edit '{"path":"src/a.tsx"}'; call t2 write '{"path":"src/a.test.tsx"}'; call t3 edit '{"path":"src/x.ts"}'
  call t4 codemode '{"code":"await tools.write({ path: \"src/b.css\", content: \"\" })"}'
  jq -cn '{type:"custom",customType:"design-routing",timestamp:"2026-12-01T10:05:00.000Z",data:{kind:"note",noteKind:"ui-edit",key:"u"}}'; } > "$R"
{ hdr /home/u/app "$R" 2026-12-01T10:02:00.000Z; jq -cn '{type:"custom",customType:"pi-subagents_launch_metadata",data:{agent:"worker"}}'
  call t1 read '{"path":"/home/u/skills/design-qa/SKILL.md"}'; call t2 edit '{"path":"src/c.vue"}'; } > "$WORK/ui/p/2026-12-01T10-02-00-000Z_worker.jsonl"
{ hdr /home/u/app "$R" 2026-12-01T10:06:00.000Z; jq -cn '{type:"custom",customType:"pi-subagents_launch_metadata",data:{agent:"design-builder"}}'
  user $'<skill name="design-craft">\n# Design craft\n</skill>'; call t1 write '{"path":"src/d.tsx"}'; } > "$WORK/ui/p/2026-12-01T10-06-00-000Z_builder.jsonl"
{ hdr /tmp/smoke "" 2026-12-01T11:00:00.000Z; call t1 edit '{"path":"x.tsx"}'; } > "$WORK/ui/p/2026-12-01T11-00-00-000Z_smoke.jsonl"
{ hdr /home/u/app "" 2026-10-01T10:00:00.000Z; call t1 edit '{"path":"old.tsx"}'; } > "$WORK/ui/p/2026-10-01T10-00-00-000Z_old.jsonl"
PI_SESSIONS_DIR="$WORK/ui" bash "$RETRO/ui-edits.sh" 2026-11-08 >"$WORK/ui.log" 2>&1; st=$?
[ "$st" -eq 0 ] && ok "ui-edits exits 0" || { no "ui-edits exit $st"; cat "$WORK/ui.log"; }
for want in 'ui_sessions: 1 roots' 'ui_edits_no_design_skill: 2 of 4 (50%)' 'workers_with_ui_edits: 1; read a design skill: 1' \
  'ui_edit_notes: 1 roots; followed by a design or design-builder launch: 1' 'actor root: 2 UI edits in 1 sessions with edits; 0 of those'; do
  grep -qF "$want" "$WORK/ui.log" && ok "ui-edits: $want" || { no "ui-edits: want [$want]"; cat "$WORK/ui.log"; }
done
# An unreadable root and its child are named as dropped, and the script exits 1 (review of e9f75ea, note 3).
mkdir -p "$WORK/ui-bad/p"; cp "$WORK/ui/p/"*_root.jsonl "$WORK/ui/p/"*_worker.jsonl "$WORK/ui-bad/p/"
printf '{"type":"message","broken\n' >> "$WORK/ui-bad/p/2026-12-01T10-00-00-000Z_root.jsonl"
PI_SESSIONS_DIR="$WORK/ui-bad" bash "$RETRO/ui-edits.sh" 2026-11-08 >"$WORK/ui-bad.log" 2>&1; st=$?
[ "$st" -eq 1 ] && grep -q '^dropped_sessions: 2$' "$WORK/ui-bad.log" && grep -q '^dropped: .*_root.jsonl (unreadable, a root)$' "$WORK/ui-bad.log" \
  && grep -q '^dropped: .*_worker.jsonl (child of unreadable root ' "$WORK/ui-bad.log" && ok "ui-edits names an unreadable root and its dropped child" || { no "ui-edits dropped sessions (exit $st)"; cat "$WORK/ui-bad.log"; }

echo "----"
[ "$FAILS" -eq 0 ] && { echo "retro tests: PASS"; exit 0; } || { echo "retro tests: $FAILS failure(s)"; exit 1; }
