#!/usr/bin/env bash
set -euo pipefail

# Deploy the standard config values into the pi-coding-agent volume and create
# the llama.cpp volume.  Pi init only copies files that don't already exist.
#
# Usage: ./init-volumes.sh

# Resolve script directory
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

AGENT_GID="${AGENT_GID:-1000}"   # the gid used by `user:` in docker-compose.yaml

# check if we're running an unsupported configuration.
if ls /run/user/*/docker.sock >/dev/null 2>&1; then
  echo "DirtClod Pie does not support rootless docker, use podman or rooted docker" >&2
  exit 1
fi

echo "Setting up pi-coding-agent volume"
src_dir_pi="$script_dir/initcontent/pi-agent-defaults"
target_dir_pi="$script_dir/volumes/pi-coding-agent/.pi-data/agent"

# Create target directory
mkdir -p "$target_dir_pi"

# Copy files from src to target only if they don't already exist
for f in "$src_dir_pi"/*.{json,md}; do
  [ -e "$target_dir_pi/$(basename "$f")" ] || cp "$f" "$target_dir_pi/"
done

# Assign ownership of copied files to rootless podman user if necessary
if docker info 2>/dev/null | grep -q 'run/user/.*/podman/podman.sock'; then
  echo "Rootless Podman detected — aligning volume ownership with agent identity"

  if ! command -v setfacl >/dev/null 2>&1; then
    echo "setfacl is required to keep new shared files group-writable without changing .ssh permissions." >&2
    echo "Install the acl package and re-run init-volumes.sh." >&2
    exit 1
  fi

  echo "Fixing ownership and permissions under pi_coding_agent ..."
  # Shared-group fixup for the agent data dirs only. .ssh is deliberately
  # excluded: SSH requires owner-only key perms; init-pi-ssh.sh manages .ssh.
  for d in .config .npm .pi-data; do
    podman unshare chown -R "$AGENT_GID:$AGENT_GID" "$script_dir/volumes/pi-coding-agent/$d"
    podman unshare chmod -R g+rwX "$script_dir/volumes/pi-coding-agent/$d"
    podman unshare find "$script_dir/volumes/pi-coding-agent/$d" \
      -type d -exec setfacl -d -m g::rwx {} +
  done
  podman unshare find "$script_dir/volumes/pi-coding-agent/.config" \
    "$script_dir/volumes/pi-coding-agent/.npm" \
    "$script_dir/volumes/pi-coding-agent/.pi-data" \
    -type d -exec chmod g+s {} +

  echo "Fixing ownership and permissions under workspace ..."
  podman unshare chown -R "$AGENT_GID:$AGENT_GID" "$script_dir/volumes/workspace"
  podman unshare chmod -R g+rwX "$script_dir/volumes/workspace"
  podman unshare find "$script_dir/volumes/workspace" \
    -type d -exec setfacl -d -m g::rwx {} +
  podman unshare find "$script_dir/volumes/workspace" -type d -exec chmod g+s {} +
else
  echo "Not rootless Podman — skipping uid-mapping fix (not needed on Docker)"
fi

echo "Setting up llama.cpp volume"
mkdir -p "$script_dir/volumes/llama"
if [ ! -e "$script_dir/volumes/llama/models.ini" ]; then
  cp "$script_dir/initcontent/llama-defaults/models.ini" "$script_dir/volumes/llama/models.ini"
fi

echo "Defaults deployed."