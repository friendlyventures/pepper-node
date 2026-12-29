#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
full=$(mktemp)
quickstart=$(mktemp)
trap 'rm -f "$full" "$quickstart"' EXIT
docker compose -f compose.yaml config --format json > "$full"
docker compose -f compose.quickstart.yaml config --format json > "$quickstart"

# Compose omits extensions in its JSON output. Only the node may request
# service-local mappings. The isolated preview process must never opt in.
for template in compose.yaml compose.quickstart.yaml; do
  docker compose -f "$template" config | awk '
    /^  [^ ]/ { service = $1 }
    /^    x-yeet-udp-leases:/ {
      if (service != "node:" || $2 != "true") exit 1
      found++
    }
    END { if (found != 1) exit 1 }
  '
done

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
  jq -e '
    .services.node.environment.PEPPER_PREVIEW_SOCKET == "/run/pepper-preview/preview.sock" and
    (.services.node.depends_on == null) and
    .services.preview.image == .services.node.image and
    (.services.node.volumes | map(.source) | index("pepper-preview-ipc") != null) and
    .services.preview.user == "10002:10001" and
    .services.preview.network_mode == "none" and
    .services.preview.entrypoint == ["/usr/local/lib/pepper/pepper-node"] and
    .services.preview.command == ["preview-service", "--socket", "/run/pepper-preview/preview.sock"] and
    .services.preview.read_only == true and
    (.services.preview.cap_drop | index("ALL") != null) and
    (.services.preview.security_opt | index("no-new-privileges:true") != null) and
    (.services.preview.mem_limit | tonumber) <= 1610612736 and
    .services.preview.pids_limit <= 64 and
    (.services.preview.volumes | map(.source) == ["pepper-preview-ipc"]) and
    .services.preview.tmpfs == ["/data:size=1m,noexec,nosuid,nodev,uid=10002,gid=10001"] and
    (.services.preview.ports == null) and
    (.services.preview.environment == null) and
    .volumes."pepper-preview-ipc".driver_opts.type == "tmpfs" and
    (.volumes."pepper-preview-ipc".driver_opts.o | contains("uid=10002,gid=10001,mode=0750"))
  ' "$file" > /dev/null
done
jq -e '.services.node.environment.PEPPER_ALLOW_REGISTRATION == "false"' "$full" > /dev/null
echo 'Compose security defaults verified'
