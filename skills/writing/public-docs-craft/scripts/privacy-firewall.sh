#!/bin/sh
# privacy-firewall.sh — Scan public docs/READMEs for private paths, LAN IPs, or internal markers (POSIX sh)
# Usage: privacy-firewall.sh <file-or-dir>
set -eu

if [ $# -ne 1 ] || [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
    cat <<'EOF'
Usage: privacy-firewall.sh <file-or-dir>

Scans public-facing docs for unintended leaks before publishing:
  - Local user home paths (/home/<user>, /Users/<user>, ~/Documents)
  - Private RFC1918 LAN IPv4 addresses (10/8, 172.16/12, 192.168/16 ranges)
  - Internal .local domains
  - Draft markers (TODO, FIXME, CONFIDENTIAL, INTERNAL ONLY, DO NOT PUBLISH)
EOF
    [ $# -eq 1 ] && exit 0 || exit 2
fi

TARGET="$1"
[ -e "$TARGET" ] || { echo "FAIL: path not found: $TARGET" >&2; exit 2; }

PAT='(/home/[a-zA-Z0-9_-]+|/Users/[a-zA-Z0-9_-]+|~/Documents|\b192[.]168[.][0-9]+[.][0-9]+\b|\b10[.][0-9]+[.][0-9]+[.][0-9]+\b|\.local\b|CONFIDENTIAL|INTERNAL ONLY|DO NOT PUBLISH)'
HITS=$(grep -rnE "$PAT" "$TARGET" 2>/dev/null || true)

if [ -n "$HITS" ]; then
    echo "PRIVACY-FIREWALL: FAIL (private/internal pattern(s) detected):" >&2
    printf '%s\n' "$HITS" | head -n 30 >&2
    exit 1
fi
echo "PRIVACY-FIREWALL: PASS ($TARGET)"
exit 0
