#!/usr/bin/env bash
# results-compare.sh - compare two OpenSCAP result sets rule by rule.
#
# Reports the pass/fail tally for each scan and then every rule whose result
# changed between them, so a remediation claim can be tied to named rules
# instead of a change in the totals.
#
# Accepts either XCCDF results XML or the HTML report that oscap generates.
#
# Usage: ./results-compare.sh <baseline> <after>
#        ./results-compare.sh                # uses the defaults below
#
# Exit codes:
#   0  comparison completed
#   2  an input file is missing, or no rule results could be parsed

set -euo pipefail

BASELINE="${1:-report-baseline.html}"
AFTER="${2:-report-after.html}"

for f in "$BASELINE" "$AFTER"; do
    if [[ ! -r "$f" ]]; then
        echo "ERROR: cannot read '$f'" >&2
        echo "Usage: $0 <baseline> <after>" >&2
        exit 2
    fi
done

# Emit "<rule-id><TAB><result>" for every rule in an XCCDF XML or oscap HTML file.
parse_results() {
    local file="$1"
    case "$file" in
        *.xml)
            # Put each tag on its own line so pretty-printed and single-line
            # XML parse the same way, then pair each idref with its <result>.
            sed 's/</\n</g' "$file" | awk '
                /^<rule-result/ {
                    id = ""
                    if (match($0, /idref="[^"]+"/))
                        id = substr($0, RSTART + 7, RLENGTH - 8)
                    next
                }
                /^<result>/ && id != "" {
                    r = $0
                    sub(/^<result>/, "", r)
                    print id "\t" r
                    id = ""
                }
            '
            ;;
        *.html|*.htm)
            sed 's/</\n</g' "$file" | awk '
                /^<tr / && /rule-overview-leaf-/ {
                    if (match($0, /data-tt-id="[^"]+"/)) {
                        id = substr($0, RSTART + 12, RLENGTH - 13)
                        if (match($0, /rule-overview-leaf-[a-z]+/)) {
                            r = substr($0, RSTART + 19, RLENGTH - 19)
                            print id "\t" r
                        }
                    }
                }
            '
            ;;
        *)
            echo "ERROR: '$file' is not a recognised .xml or .html result file" >&2
            exit 2
            ;;
    esac | sed 's/xccdf_org\.ssgproject\.content_rule_//' | sort -u
}

tab="$(printf '\t')"
b_tmp="$(mktemp)"; a_tmp="$(mktemp)"
trap 'rm -f "$b_tmp" "$a_tmp"' EXIT

parse_results "$BASELINE" > "$b_tmp"
parse_results "$AFTER"    > "$a_tmp"

for pair in "$BASELINE:$b_tmp" "$AFTER:$a_tmp"; do
    name="${pair%:*}"; tmp="${pair##*:}"
    count="$(wc -l < "$tmp")"
    if [[ "$count" -eq 0 ]]; then
        echo "ERROR: no rule results parsed from '$name'" >&2
        exit 2
    fi
    echo "== $name  ($count rules)"
    cut -f2 "$tmp" | sort | uniq -c | sort -rn | sed 's/^/   /'
    echo
done

diff_tmp="$(mktemp)"
trap 'rm -f "$b_tmp" "$a_tmp" "$diff_tmp"' EXIT

join -t"$tab" "$b_tmp" "$a_tmp" \
  | awk -F'\t' -v OFS='\t' '$2 != $3 { print $2, $3, $1 }' \
  | sort > "$diff_tmp"

echo "== Rules whose result changed"
if [[ -s "$diff_tmp" ]]; then
    awk -F'\t' '{ printf "   %-6s -> %-6s  %s\n", $1, $2, $3 }' "$diff_tmp"
    echo
    echo "   $(wc -l < "$diff_tmp") rule(s) changed result."
else
    echo "   none"
fi

echo
echo "== Rules present in only one scan"
comm -23 <(cut -f1 "$b_tmp") <(cut -f1 "$a_tmp") | sed 's/^/   baseline only: /'
comm -13 <(cut -f1 "$b_tmp") <(cut -f1 "$a_tmp") | sed 's/^/   after only:    /'
