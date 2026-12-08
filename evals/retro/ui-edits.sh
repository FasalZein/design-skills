#!/usr/bin/env bash
# UI edits in root and worker sessions with no design skill: design-routing spec Part 6 row 5, by the method of
# root-ui-work.md (retro of 2026-12-08), without its hand curation.
# Usage: evals/retro/ui-edits.sh [SINCE]   (SINCE compares with session file names; default 2026-11-08, root-ui-work.md)
# Roots: session files on or after SINCE whose header has no parentSession and whose cwd is not under /tmp or
# /private/tmp (harness smoke tests). Children: files whose parentSession is such a root, by agent in launch metadata.
# UI file: a path matching design-craft's frontmatter globs (spec Part 5), minus *.test.* and *.spec.* files.
# UI edit: an edit or write call to a UI file, direct or as tools.edit/tools.write inside a codemode script.
# Design skill: design-craft, every Skill of its Routing table, gridlines, hairline-*, frontend-design, motion-*
# (root-ui-work.md). In context when a tool result holds <skill_dir>.../skills/<name></skill_dir>, a user message holds
# <skill name="<name>">, an owner /skill:<name> message came, or a tool call names skills/<name> (root-ui-work.md).
# UI sessions: roots where the root or a direct child edited a UI file, or that launched design or design-builder.
# Notes: roots and workers with a design-routing ui-edit note record, and design or design-builder children of the
# root that started after the first such note.
# Exit 1 on an unreadable sessions folder, design-craft file, or session file.
set -o pipefail
SINCE=${1:-2026-11-08}
SESSIONS=${PI_SESSIONS_DIR:-$HOME/.pi/agent/sessions}
RETRO=$(cd "$(dirname "$0")" && pwd)
CRAFT=${DESIGN_CRAFT:-$(dirname "$(dirname "$RETRO")")/design-craft/SKILL.md}
[ -r "$CRAFT" ] || { echo "ui-edits: cannot read $CRAFT" >&2; exit 1; }
cd "$SESSIONS" || exit 1
EXT=$(sed -n '1,/^---$/{/^globs:/p;}' "$CRAFT" | grep -oE '\*\*/\*\.[A-Za-z0-9]+' | sed 's/.*\.//' | paste -sd'|' -)
[ -n "$EXT" ] || { echo "ui-edits: no globs line in $CRAFT" >&2; exit 1; }
NAMES=$(awk '/^## Routing table/{f=1; next} f && /^## /{exit} f && /^\|/' "$CRAFT" | awk -F'|' 'NR>2 {gsub(/^ +| +$/,"",$4); split($4,w," "); print w[1]}' | grep -E '^[a-z0-9-]+$' | sort -u | paste -sd'|' -)
SKILLRE="(design-craft|$NAMES|gridlines|hairline-[a-z0-9-]+|frontend-design|motion-[a-z0-9-]+)"
LIST=$(mktemp) || exit 1
trap 'rm -f "$LIST"' EXIT
find . -name '*.jsonl' -type f | awk -v s="$SINCE" '{n=$0; sub(/.*\//,"",n); if (n >= s) print}' | sort > "$LIST" || exit 1
FAILS=0
OUT=$(while read -r f; do
  jq -rs --arg f "$f" --arg ext "$EXT" --arg skre "$SKILLRE" '
    (.[0] // {}) as $h
    | (map(select(.customType=="pi-subagents_launch_metadata"))[0].data.agent // "") as $agent
    | ("\\.(" + $ext + ")$") as $uire
    | def ui: type=="string" and test($uire) and (test("\\.(test|spec)\\.[^/]*$") | not);
    ([ .[] | select(.type=="message" and .message.role=="assistant") | .message.content[]? | select(.type=="toolCall") ]) as $calls
    | ([ $calls[] | select(.name=="edit" or .name=="write") | .arguments.path | select(ui) ]
       + [ $calls[] | select(.name=="codemode") | (.arguments.code // "")
           | scan("tools\\.(?:edit|write)\\s*\\(\\s*\\{[^}]*?path\\s*:\\s*[\"\\x27`]([^\"\\x27`]+)") | .[0] | select(ui) ]) as $edits
    | ("(^|[^A-Za-z0-9_-])" + $skre + "$") as $nameEnd
    | (([ .[] | select(.type=="message" and .message.role=="toolResult") | .message.content[]? | select(.type=="text") | .text
          | scan("<skill_dir>[^<]*/skills/([A-Za-z0-9._-]+)</skill_dir>") | .[0] ]
        + [ .[] | select(.type=="message" and .message.role=="user") | .message.content
            | (if type=="string" then . else ([.[]? | select(.type=="text") | .text] | join("\n")) end)
            | scan("<skill name=\"([A-Za-z0-9._-]+)\"") | .[0] ]
        + [ .[] | select(.type=="custom_message" and .customType=="skill") | .details.skills[]?.name | select(type=="string") ]
        + [ $calls[] | (.arguments|tostring) | scan("skills/([A-Za-z0-9._-]+)") | .[0] ])
       | map(select(("/" + .) | test($nameEnd))) | unique) as $ds
    | ([ .[] | select(.type=="custom" and .customType=="design-routing" and .data.kind=="note" and .data.noteKind=="ui-edit") | .timestamp ] | first // "-") as $note
    | [ $f, ($h.parentSession // "-" | sub(".*/";"")), ($h.cwd // "-"), (if $agent == "" then "-" else $agent end),
        ($edits|length), (if ($ds|length) > 0 then "yes" else "no" end), ($h.timestamp // "-"), $note ] | @tsv' "$f" || echo "FAIL	$f"
done < "$LIST") || exit 1
FAILS=$(printf '%s\n' "$OUT" | grep -c '^FAIL')
[ "$FAILS" -eq 0 ] || echo "ui-edits: $FAILS session file(s) unreadable" >&2
printf '%s\n' "$OUT" | grep -v '^FAIL' | awk -F'\t' '
  NF<8 {next}
  { n=$1; sub(/.*\//,"",n); file[NR]=n; par[NR]=$2; cwd[NR]=$3; ag[NR]=$4; ed[NR]=$5; ds[NR]=$6; st[NR]=$7; note[NR]=$8; N=NR
    if ($2=="-" && $3 !~ /^\/(private\/)?tmp(\/|$)/) root[n]=NR }
  END {
    for (i=1;i<=N;i++) if (par[i] in root) { r=par[i]; kids[r]=kids[r] " " i
      if (ed[i]>0 || ag[i]=="design" || ag[i]=="design-builder") ui[r]=1 }
    for (r in root) if (ed[root[r]]>0) ui[r]=1
    for (r in ui) { nui++; i=root[r]; k="root"; E[k]+=ed[i]; if (ed[i]>0) { S[k]++; if (ds[i]=="yes") D[k]++; else Z+=ed[i] }
      T+=ed[i]
      c=split(kids[r], ids, " "); for (j=1;j<=c;j++) { x=ids[j]; k=ag[x]; if (k=="-") k="other"; E[k]+=ed[x]; T+=ed[x]
        if (ed[x]>0) { S[k]++; if (ds[x]=="yes") D[k]++; else Z+=ed[x] } }
      first=""; if (note[i]!="-") first=note[i]
      for (j=1;j<=c;j++) { x=ids[j]; if (ag[x]=="worker" && note[x]!="-" && (first=="" || note[x]<first)) first=note[x] }
      if (first!="") { nn++; for (j=1;j<=c;j++) { x=ids[j]; if ((ag[x]=="design" || ag[x]=="design-builder") && st[x] > first) { nf++; break } } } }
    printf "ui_sessions: %d roots (root or direct child edited a UI file, or design/design-builder launched)\n", nui
    for (k in E) printf "actor %s: %d UI edits in %d sessions with edits; %d of those sessions had a design skill\n", k, E[k], S[k], D[k]+0
    printf "ui_edits_no_design_skill: %d of %d (%.0f%%)\n", Z, T, (T ? 100*Z/T : 0)
    printf "workers_with_ui_edits: %d; read a design skill: %d\n", S["worker"]+0, D["worker"]+0
    printf "ui_edit_notes: %d roots; followed by a design or design-builder launch: %d\n", nn+0, nf+0 }' | sort
[ "$FAILS" -eq 0 ] || exit 1
