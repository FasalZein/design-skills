#!/usr/bin/env bash
# Index design and design-builder child sessions into a TSV, one row per session.
# Usage: evals/retro/index.sh [OUT.tsv]   (default: ~/.pi/artifacts/retro/sessions.tsv)
# Skills count as loaded only when their text came back in a tool result: a frontmatter block
# that holds a "name: <skill>" and a "description:" line, in any order (or the two lines adjacent), or a section of a
# <skill>/SKILL.md read whose result holds a markdown heading, or a read of one file under
# skills/<skill>/references/ whose returned lines match that file on disk. Paths in call arguments alone
# do not count (a read can fail, be cut by the tool-result cap, or name a template).
# Error results never count. Tool-result text is matched also after decoding its JSON-escaped string literals (two levels, as
# pi-better-skills' skill-load-evidence.ts). Two more sources put the whole body in front of the model and count
# (design-routing spec Part 3): an owner /skill:name custom message (customType "skill", details.skills[].name),
# and a <skill name="..."> block, closed by a </skill> line, in a user message (inject-skills).
# Those two go to skills_injected, not skills_returned, so skills_returned and skill_count keep the baseline meaning.
# Columns after file: skill_context and skill_probes (spec Part 6 row 1, routing-options.md F3 and F4), and the
# columns read from customType "design-routing" records (spec Part 6 "Records"; see README).
# Passes come from the report artifact the final RESULT message names; the final message itself
# is the fallback. Exit 1 on unreadable input, a failed write or a PARSE_FAIL row.
set -o pipefail
OUT=${1:-$HOME/.pi/artifacts/retro/sessions.tsv}
case $OUT in /*) ;; *) OUT=$PWD/$OUT;; esac
SESSIONS=${PI_SESSIONS_DIR:-$HOME/.pi/agent/sessions}
RETRO=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$(dirname "$OUT")" || exit 1
cd "$SESSIONS" || exit 1
LIST=$(mktemp) || exit 1
trap 'rm -f "$LIST"' EXIT
rg -l -m1 '"customType":"pi-subagents_launch_metadata".*"agent":"design(-builder)?"' -g '*.jsonl' . > "$LIST"
[ $? -le 1 ] || { echo "index: session search failed in $SESSIONS" >&2; exit 1; }
# rg walks folders in parallel, so its file order changes between runs. Sort for a stable row order.
sort -o "$LIST" "$LIST"
printf 'start\tagent\tmodel\tbytes\tturns\tuser_msgs\tpeak_ctx\tout_tok\tcost\tdur_min\terrors\tbrowser_cmds\tskills_returned\tskill_count\tasks\tpasses_applied\tpasses_na\tpasses\tresult\ttitle\tfile\tskill_context\tskill_probes\trouting_notes\trows_fired\trows_loaded\tclaim_notes\tclaim_notes_fixed\tfinal_only_claims\tskills_injected\n' > "$OUT" \
  || { echo "index: cannot write $OUT" >&2; exit 1; }
PARSE_FAILS=0
# A reference read counts when at least 3 of its returned lines (8 or more characters; first 40) are lines of
# the file, and they are at least half of those lines: tool notes and a cut last line do not break a match.
REF_MIN_LINES=3
ref_skills() { # session file -> comma list of skills whose reference file content came back
  local skill path text n m found=""
  while IFS=$'\t' read -r skill path text; do
    path=${path/#\~/$HOME}
    [ -f "$path" ] || continue
    n=0; m=0
    while IFS= read -r line; do
      n=$((n+1)); grep -qxF -- "$line" "$path" && m=$((m+1))
    done < <(printf '%s' "$text" | base64 -D | sed 's/\r$//' | awk 'length($0) >= 8' | head -40)
    [ "$m" -ge "$REF_MIN_LINES" ] && [ $((m*2)) -ge "$n" ] && found="$found,$skill"
  done < <(jq -rs '
    ([ .[] | select(.type=="message" and .message.role=="assistant") | .message.content[]? | select(.type=="toolCall")
       | {key: .id, value: (.arguments|tostring)} ] | from_entries) as $args
    | .[] | select(.type=="message" and .message.role=="toolResult" and .message.isError != true)
    | ([ ($args[.message.toolCallId] // "") | scan("((?:~|/)[^\"\\\\\\s]*/skills/([A-Za-z0-9._-]+)/references/[A-Za-z0-9._/-]+\\.md)") ] | unique_by(.[0])) as $p
    | select(($p|length)==1)
    | [ $p[0][1], $p[0][0], ([.message.content[]? | select(.type=="text") | .text] | join("\n") | @base64) ] | @tsv' "$1" 2>/dev/null)
  printf '%s' "${found#,}"
}
while read -r f; do
  bytes=$(stat -f %z "$f")
  refs=$(ref_skills "$f")
  jq -L "$RETRO" -rs --arg f "$f" --arg bytes "$bytes" --arg refs "$refs" '
    include "passes";
    def calls: [.[] | select(.type=="message" and .message.role=="assistant") | .message.content[]? | select(.type=="toolCall")];
    def results: [.[] | select(.type=="message" and .message.role=="toolResult")];
    def ok_results: [results[] | select(.message.isError != true)];
    # Contents of double-quoted literals that hold an escape, decoded (a codemode result serialised as JSON).
    def decoded: [ scan("\"((?:[^\"\\\\\n]|\\\\.)*)\"") | .[0] | select(test("\\\\"))
      | ("\"" + . + "\"" | fromjson?) | select(type=="string") ] | join("\n");
    def with_decoded: . as $t | ($t | decoded) as $d1
      | if $d1 == "" then $t else ($d1 | decoded) as $d2 | [$t, $d1, $d2] | map(select(. != "")) | join("\n") end;
    def raw_text_of: [.message.content[]? | select(.type=="text") | .text] | join("\n");
    def text_of: raw_text_of | with_decoded;
    def user_text: .message.content | if type=="string" then . else ([.[]? | select(.type=="text") | .text] | join("\n")) end;
    # Spec R8: entries joined by " / " name several skills; a name is the text before the first space or "(".
    def pass_names: split(" / ")[] | sub("^\\s+";"") | sub("[ (].*$";"") | select(. != "");
    # A section: a markdown heading followed by a body line (a heading list holds no section).
    def holds_section: split("\n") | map(sub("^[0-9]+[:-]";"")) | (map(test("^#{2,6} \\S")) | index(true)) as $h
      | $h != null and (.[($h+1):] | any(test("\\S") and (test("^#{1,6} ") | not) and (. != "--")));
    # A report line "RESULT: X" with a filled value (a template line holds "|" alternatives).
    def result_of: [ split("\n")[] | select(test("^RESULT:") and (test("\\|") | not)) | capture("^RESULT:\\s*(?<r>[A-Z]+)").r ] | first // "none";
    (map(select(.customType=="pi-subagents_launch_metadata"))[0].data) as $m
    | (map(select(.type=="message" and .message.role=="assistant"))) as $a
    | (map(select(.type=="message" and .message.role=="user")) | length) as $u
    | ([ $a[] | .message.usage | ((.input//0)+(.cacheRead//0)+(.cacheWrite//0)) ] | max // 0) as $peak
    | ([ $a[] | .message.usage.output // 0 ] | add // 0) as $out
    | ([ $a[] | .message.usage.cost.total // 0 ] | add // 0) as $cost
    | ([ .[] | .timestamp? // empty | select(type=="string") ]) as $ts
    | ([ .[] | select(.type=="message" and .message.role=="toolResult" and (.message.isError==true)) ] | length) as $err
    | calls as $calls
    | ([ $calls[] | {key: .id, value: (.arguments|tostring)} ] | from_entries) as $argsById
    | ([ $calls[] | (.arguments|tostring) ]) as $c
    | ([ $c[] | scan("agent-browser[a-z-]*") ] | length) as $br
    | ([ $calls[] | select(.name=="ask_user") ] | length
       + ([ $calls[] | select(.name=="codemode") | (.arguments.code // "") | scan("tools\\.ask_user\\s*\\(") ] | length)) as $asks
    # Every pair of adjacent "---" lines, so a body rule cannot hide the next skill'"'"'s frontmatter.
    # Error results never count (design-routing spec Part 3, P-E2), in every rule.
    | ([ ok_results[] | text_of | split("\n") as $l | [range(0; $l|length) | select($l[.]=="---")] as $fx
         | range(0; ($fx|length)-1) as $k | $l[($fx[$k]+1):$fx[$k+1]] | join("\n")
         | select(test("(^|\n)description:")) | capture("(^|\n)name: *(?<n>[A-Za-z0-9._-]+) *(\n|$)")?.n ]) as $fm
    # Also a "name:" line directly followed by "description:" (a fence glued to other output, a cut result).
    | ([ ok_results[] | text_of | split("\n") as $l | range(0; ($l|length)-1) as $i
         | select(($l[$i]|test("^name: *[A-Za-z0-9._-]+ *$")) and ($l[$i+1]|test("^description:")))
         | $l[$i] | sub("^name: *";"") | sub(" *$";"") ]) as $pair
    # The folder of the SKILL.md path names the skill unless the frontmatter before the first heading of the result names
    # another skill (the heading belongs to that file; a skill folder can differ from its frontmatter name). A "name:"
    # line after the heading is other output in the same result and does not decide.
    | ([ ok_results[] | (text_of) as $t | select($t | holds_section)
         | ($t | split("\n") | map(sub("^[0-9]+[:-]";"")) | ((map(test("^#{2,6} \\S")) | index(true)) // length) as $h
            | [ .[0:$h][] | select(test("^name: *[A-Za-z0-9._-]+ *$")) | sub("^name: *";"") | sub(" *$";"") ] | last) as $named
         | ($argsById[.message.toolCallId] // "") | [scan("(?:^|/)([A-Za-z0-9._-]+)/SKILL\\.md") | .[0]] | unique
         | select(length==1) | .[0] | select(. as $d | $named == null or $named == $d) ]) as $sec
    # An owner /skill:name command: a custom_message of customType "skill".
    | ([ .[] | select(.type=="custom_message" and .customType=="skill") | .details.skills[]?.name | select(type=="string") ]) as $owner
    # An injected skill: a line that opens <skill name="x"> in a user message, closed by a later </skill> line.
    | ([ .[] | select(.type=="message" and .message.role=="user") | user_text | split("\n") as $l
         | range(0; $l|length) as $i | select($l[$i] | test("^<skill name=\"[A-Za-z0-9._-]+\""))
         | select($l[($i+1):] | index(["</skill>"]) != null)
         | $l[$i] | capture("^<skill name=\"(?<n>[A-Za-z0-9._-]+)\"").n ]) as $inj
    # skills_returned keeps the tool-result definition of the baseline; skills_injected holds owner and injected skills.
    | (($fm + $pair + $sec + ($refs | split(",") | map(select(. != "")))) | unique) as $sk
    | (($owner + $inj) | unique) as $skInj
    | (($sk + $skInj) | unique) as $ev
    # pi-better-skills marks a SKILL.md read it handled with <skill_context><skill_dir>.../<name></skill_dir>.
    | ([ ok_results[] | raw_text_of | scan("<skill_dir>[^<\n]*/([A-Za-z0-9._-]+)</skill_dir>") | .[0] ] | unique) as $ctx
    # A probe: an ls, find, wc or test call on a path under a skills folder (routing-options.md F4).
    | ([ $c[] | select(test("(^|[^A-Za-z0-9_.-])(ls|find|wc|test)\\s[^\\n;|&]*skills/")) ] | length) as $probes
    | ([ .[] | select(.type=="custom" and .customType=="design-routing") | .data ]) as $rec
    | ([ $rec[] | select(.kind=="note") ]) as $notes
    | ([ $a[] | .message.content[]? | select(.type=="text") | .text ] | map(select(test("(^|\n)RESULT:"))) | last // "") as $final
    | ($final | capture("(^|\n)ARTIFACT:\\s*(?<p>/[^\n]*?)\\s*(\n|$)")?.p // "") as $art
    | ([ $calls[] | select(.name=="write" and $art != "" and .arguments.path == $art) | .arguments.content ] | last // $final) as $rep
    | ($rep | passes_of) as $ps
    | ($final | result_of) as $res
    | ([ $rec[] | select(.kind=="fact") | .facts.traces[]? | {level, skill} ] | unique) as $fired
    | ([ $ps[] | select(.status=="applied") | .pass | pass_names | select(. as $p | $ev | index($p) | not) ] | unique) as $unsup
    # A claim note is fixed when no name it flagged (the last flagged report or final fact before it) is still an
    # applied entry without its skill text at the end of the session.
    | ([ to_entries[] | select(.value.type=="custom" and .value.customType=="design-routing") ]) as $recIx
    | ([ $recIx[] | select(.value.data.kind=="note" and .value.data.noteKind=="claim") | .key as $k
         | ([ $recIx[] | select(.key < $k and .value.data.kind=="fact")
              | ((.value.data.facts.report.flagged // []) + (.value.data.facts.final.flagged // [])) | select(length > 0) ] | last // []) as $fl
         | select(($fl|length) > 0 and ([ $fl[] | select(. as $n | $unsup | index($n)) ] | length) == 0) ] | length) as $fixed
    | [ ($ts[0] // "")[0:16], $m.agent, ($m.modelRef // $m.model // ""), $bytes, ($a|length), $u, $peak, $out, ($cost*100|round/100),
        (if ($ts|length)>0 then (((($ts|last)|sub("\\.[0-9]+Z$";"Z")|fromdate) - (($ts[0])|sub("\\.[0-9]+Z$";"Z")|fromdate))/60|floor) else 0 end),
        $err, $br, ($sk|join(",")), ($sk|length), $asks,
        ([ $ps[] | select(.status=="applied") ] | length), ([ $ps[] | select(.status=="n/a") ] | length),
        ([ $ps[] | "\(.pass) -> \(.status): \(.change)" ] | join("; ") | gsub("[\t\n]";" ")),
        $res, ($m.title // "" | gsub("[\t\n]";" ")), $f,
        ($ctx|join(",")), $probes,
        ([ $notes[] | select(.noteKind=="level" or .noteKind=="trigger") ] | length),
        ([ $fired[] | "\(.level):\(.skill)" ] | join(";")),
        ([ $fired[] | select(.skill as $s | $ev | index($s)) | "\(.level):\(.skill)" ] | join(";")),
        ([ $notes[] | select(.noteKind=="claim") ] | length), $fixed,
        ([ $rec[] | select(.kind=="fact") | .facts.final.flagged[]? ] | unique | length), ($skInj|join(",")) ] | @tsv' "$f" 2>"${ERRLOG:-/dev/null}" \
    || { printf 'PARSE_FAIL\t%s\n' "$f"; PARSE_FAILS=$((PARSE_FAILS+1)); }
done < "$LIST" >> "$OUT" || { echo "index: cannot write $OUT" >&2; exit 1; }
echo "index: $(($(wc -l < "$OUT") - 1)) sessions -> $OUT"
[ "$PARSE_FAILS" -eq 0 ] || { echo "index: $PARSE_FAILS PARSE_FAIL row(s)" >&2; exit 1; }
