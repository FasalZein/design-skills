#!/usr/bin/env bash
# Time measures of design-routing spec Part 6 row 4, by the methods of zero-skill-and-loading.md finding 1 and
# builders-not-done.md finding 1 (retro of 2026-12-08), over the sessions of an index.sh TSV.
# Usage: evals/retro/clock.sh [sessions.tsv]   (default: ~/.pi/artifacts/retro/sessions.tsv)
# Prints one SESSION line per counted session and a summary:
# - loaded_time: final LOADED fields that name time, of the sessions with a final LOADED field.
# - partial_time_early: design-builder runs whose final message reports PARTIAL for time, in one segment (no user
#   message after the launch brief), that ended before the wrap-up interrupt (timeout x timeoutWarnThreshold from the
#   session's launch metadata), of all design-builder PARTIAL (time) runs.
# - guess_ratio: every "N minutes gone / in / used" phrase in thinking blocks, divided by the minutes since the
#   session file's first timestamp at that message; median, and statements above 1.5x, within 0.67-1.5x, below 0.67x.
# Exit 1 on unreadable input or a session file jq cannot read.
set -o pipefail
TSV=${1:-$HOME/.pi/artifacts/retro/sessions.tsv}
case $TSV in /*) ;; *) TSV=$PWD/$TSV;; esac
SESSIONS=${PI_SESSIONS_DIR:-$HOME/.pi/agent/sessions}
[ -f "$TSV" ] && [ -r "$TSV" ] || { echo "clock: cannot read $TSV" >&2; exit 1; }
cd "$SESSIONS" || exit 1
FAILS=0
ROWS=$(awk -F'\t' 'NR==1{for(i=1;i<=NF;i++) h[$i]=i; next} $1!="PARSE_FAIL" && h["file"] {print $(h["agent"]) "\t" $(h["file"])}' "$TSV") || exit 1
OUT=$(while IFS=$'\t' read -r agent f; do
  [ -n "$f" ] || continue
  jq -rs --arg agent "$agent" --arg f "$f" '
    def ts: sub("\\.[0-9]+Z$";"Z") | fromdate;
    def field(name): split("\n") | (map(test("^" + name + ":")) | index(true)) as $i
      | if $i == null then null else .[$i:] | (.[0] |= sub("^" + name + ":";""))
        | .[0:1] + (.[1:] | until(length==0 or (.[0]|test("^[A-Z]+:")); .[1:]) as $rest | .[0:(length-($rest|length))]) | join("\n") end;
    ([ .[] | .timestamp? // empty | select(type=="string") ]) as $ts
    | (if ($ts|length) > 0 then ($ts[0]|ts) else null end) as $t0
    | (if ($ts|length) > 0 then ($ts|last|ts) else null end) as $t1
    | (map(select(.customType=="pi-subagents_launch_metadata"))[0].data // {}) as $m
    | ([ .[] | select(.type=="message" and .message.role=="assistant") | .message.content[]? | select(.type=="text") | .text ]) as $texts
    | ($texts | map(select(test("(^|\n)RESULT:"))) | last // "") as $final
    # The final LOADED field: in the final message, else the last assistant text that holds one.
    | (($final | field("LOADED")) // ($texts | map(select(test("(^|\n)LOADED:"))) | last // "" | field("LOADED"))) as $loaded
    | ([ $final | split("\n")[] | select(test("^RESULT:") and (test("\\|") | not)) | capture("^RESULT:\\s*(?<r>[A-Z]+)").r ] | first // "none") as $res
    | ($res == "PARTIAL" and ($final | test("\\(time\\)|for time|out of time|time ran out|ran out of time|time limit|time budget|not run: time|RESULT:[^\n]*\\btime\\b"; "i"))) as $ptime
    | (($m.timeout // null) | if type=="number" then . elif type=="string" then (tonumber? // null) else null end) as $to
    | (($m.timeoutWarnThreshold // null) | if type=="string" and test("^[0-9.]+%$") then (rtrimstr("%")|tonumber/100)
        elif type=="number" then (if . > 1 then ./100 else . end) else null end) as $thr
    | ([ .[] | select(.type=="message" and .message.role=="user") ] | length) as $u
    | "SESSION\t\($agent)\t\($loaded != null)\t\($loaded != null and ($loaded | test("\\btime\\b"; "i")))\t\($ptime)\t\($u)\t\(if $t0 then (($t1-$t0)/60) else 0 end)\t\(if $to and $thr then ($to*$thr/60) else "-" end)\t\($f)",
      ( .[] | select(.type=="message" and .message.role=="assistant" and (.timestamp|type)=="string") | (.timestamp|ts) as $t
        | .message.content[]? | select(.type=="thinking") | (.thinking // "")
        | scan("(?i)\\b([0-9]+(?:\\.[0-9]+)?)\\s*(?:minutes?|mins?)\\s+(?:have\\s+)?(?:gone|in|used|elapsed|passed)\\b") | .[0] | tonumber
        | select($t0 != null and ($t - $t0) > 0)
        | "GUESS\t\(.)\t\(($t - $t0)/60)\t\($f)" )' "$f" || echo "FAIL	$f"
done <<EOF
$ROWS
EOF
) || exit 1
printf '%s\n' "$OUT" | grep -q '^FAIL' && { FAILS=$(printf '%s\n' "$OUT" | grep -c '^FAIL'); echo "clock: $FAILS session file(s) unreadable" >&2; }
printf '%s\n' "$OUT" | awk -F'\t' '$1=="SESSION" && $5=="true" {early = ($6==1 && $8!="-" && $7 < $8) ? "early" : "not-early"; printf "PARTIAL_TIME\t%s\t%.1f min\tinterrupt %s min\t%s\n", early, $7, $8, $10}'
printf '%s\n' "$OUT" | awk -F'\t' '
  $1=="SESSION" {if ($3=="true") {l++; la[$2]++} if ($4=="true") {t++; ta[$2]++}
    if ($2=="design-builder" && $5=="true") {p++; if ($6==1 && $8!="-" && $7 < $8) e++}}
  $1=="GUESS" {n++; r=$2/$3; if (r>1.5) hi++; else if (r>=0.67) mid++; else lo++; s[$4]=1}
  END {printf "loaded_time: %d of %d final LOADED fields name time", t, l; for (a in ta) printf "; %s %d of %d", a, ta[a], la[a]; printf "\n"
       printf "partial_time_early: %d of %d design-builder PARTIAL (time) runs ended in one segment before the interrupt\n", e, p
       ns=0; for (k in s) ns++
       printf "guess_statements: %d in %d sessions; above 1.5x %d, 0.67-1.5x %d, below 0.67x %d\n", n, ns, hi, mid, lo}'
printf '%s\n' "$OUT" | awk -F'\t' '$1=="GUESS" {printf "%.6f\n", $2/$3}' | sort -g \
  | awk '{v[NR]=$1} END {if (NR==0) print "guess_ratio_median: -"; else printf "guess_ratio_median: %.2fx\n", (NR%2 ? v[(NR+1)/2] : (v[NR/2]+v[NR/2+1])/2)}'
[ "$FAILS" -eq 0 ] || exit 1
