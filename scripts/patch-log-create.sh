#!/usr/bin/env bash
# Teaches Terminus's log create action to read a blank Access-Token as no API
# key, as /api/display does. Firmware sends an empty token for a device that has
# none, so upstream's raw lookup answers every log post with 404. A no-op once
# patched; fails the build if the anchor line moved, so the fix is never lost
# silently. scripts/check-log-create.rb then proves the patched file behaves.
set -euo pipefail

file="${1:?usage: patch-log-create.sh <create.rb>}"
lookup='request.get_header("HTTP_ACCESS_TOKEN")'
patched="$lookup.then { it unless it.to_s.empty? }"

sed -i "s/\(find_by api_key: request\.get_header(\"HTTP_ACCESS_TOKEN\")\)\$/\1.then { it unless it.to_s.empty? }/" "$file"
grep -qF "$patched" "$file" || { echo "anchor not found in $file" >&2; exit 1; }
