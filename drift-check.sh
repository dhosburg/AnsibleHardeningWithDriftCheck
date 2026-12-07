#!/usr/bin/env bash
# drift-check.sh - compare a host against the Ansible hardening baseline.
#
# Exit codes:
#   0  compliant    - no task would change
#   1  drifted      - at least one task would change
#   2  undetermined - the playbook failed, or its output could not be parsed
#
# Usage: ./drift-check.sh [playbook]   (default: site.yml)

set -euo pipefail

PLAYBOOK="${1:-site.yml}"
LOG="drift-check-$(date +%Y%m%dT%H%M%S).log"

if ! ansible-playbook "$PLAYBOOK" --check --diff -K > "$LOG" 2>&1; then
    echo "ERROR: playbook failed to run (see $LOG)" >&2
    exit 2
fi

changed="$(grep -m1 -oE 'changed=[0-9]+' "$LOG" | cut -d= -f2)" || changed=""

if [[ -z "$changed" ]]; then
    echo "ERROR: could not parse a changed= count from $LOG" >&2
    exit 2
fi

if [[ "$changed" -gt 0 ]]; then
    echo "DRIFT DETECTED: ${changed} task(s) would change (see $LOG)"
    grep -E '^(TASK|changed:)' "$LOG" || true
    exit 1
fi

echo "NO DRIFT: host matches baseline (see $LOG)"
exit 0
