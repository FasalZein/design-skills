#!/usr/bin/env bash
# Builders that stop for time on their own guess (design-routing spec Part 6 row 4, cut to one count by the owner's
# decision of 2026-12-08: a builder never stops or skips work for time on its own guess; only the harness interrupt
# ends work early). Over the design-builder sessions of an index.sh TSV.
# Usage: evals/retro/clock.sh [sessions.tsv]   (default: ~/.pi/artifacts/retro/sessions.tsv)
# Counted: a bounded design-builder run (launch metadata holds timeout and timeoutWarnThreshold) whose final report
# gives time as the reason for unfinished or skipped work, although the run ended before its interrupt point:
# - route "result": the RESULT line reads PARTIAL (... time ...);
# - route "not-run": a LOADED or PASSES entry of the final report reads "not run" with time in its reason
#   ("<name> -> not run: time", "<trigger> -> <name> (not run: time)").
# Interrupt point: the harness record first. A run whose session holds pi-subagents' wrap-up prompt (a user message
# "...interrupted your previous active operation at the warning threshold...", runtime/timeout-wrap-up.ts) reached
# its interrupt and is never counted. Otherwise the run ended before it when its last segment (from the last user
# message to the last entry; a resume starts a fresh clock, runtime/resume-service.ts) is shorter than
# timeout x timeoutWarnThreshold of the launch metadata.
# Prints one TIME_STOP line per counted run and a summary. Exit 1 on unreadable input or a session file jq cannot read.
set -o pipefail
TSV=${1:-$HOME/.pi/artifacts/retro/sessions.tsv}
case $TSV in /*) ;; *) TSV=$PWD/$TSV;; esac
SESSIONS=${PI_SESSIONS_DIR:-$HOME/.pi/agent/sessions}
[ -f "$TSV" ] && [ -r "$TSV" ] || { echo "clock: cannot read $TSV" >&2; exit 1; }
cd "$SESSIONS" || exit 1
ROWS=$(awk -F'\t' 'NR==1{for(i=1;i<=NF;i++) h[$i]=i; next} $1!="PARSE_FAIL" && h["file"] && $(h["agent"])=="design-builder" {print $(h["file"])}' "$TSV") || exit 1
WRAP='interrupted your previous active operation at the warning threshold'
OUT=$(while IFS= read -r f; do
  [ -n "$f" ] || continue
  jq -rs --arg f "$f" --arg wrap "$WRAP" '
    def ts: sub("\\.[0-9]+Z$";"Z") | fromdate;
    def field(name): split("\n") | (map(test("^" + name + ":")) | index(true)) as $i
      | if $i == null then "" else .[$i:] | (.[0] |= sub("^" + name + ":";""))
        | .[0:1] + (.[1:] | until(length==0 or (.[0]|test("^[A-Z]+:")); .[1:]) as $rest | .[0:(length-($rest|length))]) | join("\n") end;
    def utext: .message.content | if type=="string" then . else ([.[]? | select(.type=="text") | .text] | join("\n")) end;
    # The last launch metadata: a resume writes its own entry and can set a new timeout (pi-subagents resume-service.ts).
    (map(select(.customType=="pi-subagents_launch_metadata")) | last | .data // {}) as $m
    | (($m.timeout // null) | if type=="number" then . elif type=="string" then (tonumber? // null) else null end) as $to
    | (($m.timeoutWarnThreshold // null) | if type=="string" and test("^[0-9.]+%$") then (rtrimstr("%")|tonumber/100)
        elif type=="number" then (if . > 1 then ./100 else . end) else null end) as $thr
    | ([ .[] | .timestamp? // empty | select(type=="string") ] | last) as $tl
    | ([ .[] | select(.type=="message" and .message.role=="user") ]) as $users
    | ($users | any(utext | contains($wrap))) as $wrapped
    | ([ $users[] | .timestamp | select(type=="string") ] | last) as $seg
    | ([ .[] | select(.type=="message" and .message.role=="assistant") | .message.content[]? | select(.type=="text") | .text ]
       | map(select(test("(^|\n)RESULT:"))) | last // "") as $final
    | ($final | capture("(^|\n)ARTIFACT:\\s*(?<p>/[^\n]*?)\\s*(\n|$)")?.p // "") as $art
    | ([ .[] | select(.type=="message" and .message.role=="assistant") | .message.content[]? | select(.type=="toolCall" and .name=="write" and $art != "" and .arguments.path==$art) | .arguments.content ] | last // "") as $artrep
    # The design-craft RESULT rule: "its RESULT is PARTIAL, with the reason time or scope".
    | ($final | split("\n") | any(test("^RESULT:\\s*PARTIAL\\s*\\([^)]*\\btime\\b"; "i"))) as $rres
    # A not-run entry whose reason holds the word time, in the final message or the report it names.
    | ([ $final, $artrep ] | map(field("LOADED") + "\n" + field("PASSES")) | join("\n")
       | test("not run\\s*:[^\\n;)]*\\btime\\b"; "i")) as $rnr
    | ($to != null and $thr != null) as $bounded
    | (if $bounded and $seg != null and $tl != null then (($tl|ts) - ($seg|ts)) / 60 else null end) as $mins
    | ($bounded and ($wrapped | not) and $mins != null and $mins < ($to * $thr / 60)) as $before
    | [ "RUN", $f, $bounded, $wrapped, $before, $rres, $rnr, ($mins // "-"), (if $bounded then $to*$thr/60 else "-" end) ] | @tsv' "$f" \
    || printf 'FAIL\t%s\n' "$f"
done <<EOF
$ROWS
EOF
) || exit 1
FAILS=$(printf '%s\n' "$OUT" | grep -c '^FAIL')
[ "$FAILS" -eq 0 ] || echo "clock: $FAILS session file(s) unreadable" >&2
printf '%s\n' "$OUT" | awk -F'\t' '
  $1=="RUN" && $3=="true" { b++
    if ($5=="true" && ($6=="true" || $7=="true")) { n++; if ($6=="true") r++; if ($7=="true") x++
      route = ($6=="true" && $7=="true") ? "result+not-run" : ($6=="true" ? "result" : "not-run")
      printf "TIME_STOP\t%s\t%.1f min of %s before the interrupt\t%s\n", route, $8, $9, $2 } }
  END { printf "time_stops_before_interrupt: %d of %d bounded design-builder runs\n", n+0, b+0
        printf "  by RESULT PARTIAL (time): %d; by a not-run entry for time: %d (a run can hold both)\n", r+0, x+0 }'
[ "$FAILS" -eq 0 ] || exit 1
