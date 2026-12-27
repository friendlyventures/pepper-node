#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
full=$(mktemp)
quickstart=$(mktemp)
trap 'rm -f "$full" "$quickstart"' EXIT
docker compose -f compose.yaml config --format json > "$full"
docker compose -f compose.quickstart.yaml config --format json > "$quickstart"

# The full operator template must fail closed, and neither template may put
# the private setup page on a public interface or grant extra container powers.
for file in "$full" "$quickstart"; do
  jq -e '
    .services.node.read_only == true and
    (.services.node.cap_drop | index("ALL") != null) and
    (.services.node.security_opt | index("no-new-privileges:true") != null) and
    (.services.node.ports | length == 1) and
    .services.node.ports[0].host_ip == "127.0.0.1" and
    .services.node.ports[0].target == 8782
  ' "$file" > /dev/null
done
jq -e '.services.node.environment.PEPPER_ALLOW_REGISTRATION == "false"' "$full" > /dev/null
echo 'Compose security defaults verified'
