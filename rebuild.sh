#!/bin/bash
# Delete the dev VM and build a new one (README.md, "Rebuild" and step 6).
# Run on the Mac as yourself, from the shared copy of this repo:
#   /Users/Shared/agent-vm/rebuild.sh
# BOT comes from the environment, or you are asked for it.
# BOT_EMAIL is built from the GitHub account ID unless you set it.
# It asks all its questions before it changes anything. Any answer but y stops it.
# It is safe to run again after a failed or interrupted build.
set -euo pipefail

VM_USER=agentvm
VM_NAME=dev
VM_DIR=/Users/$VM_USER/.lima/$VM_NAME
SSH_HOST='[127.0.0.1]:60022'
KNOWN_HOSTS="$HOME/.ssh/known_hosts"

die() {
  echo "rebuild: $*" >&2
  exit 1
}

confirm() {
  local answer
  printf '\n%s Are you sure? [y/N] ' "$1"
  read -r answer || return 1
  [ "$answer" = y ] || [ "$answer" = Y ]
}

vm() {
  sudo -u "$VM_USER" -H "$LIMACTL" "$@"
}

main() {
  local dir id has_vm=0 has_key=0

  [ "$(id -u)" -ne 0 ] || die "run as yourself, not with sudo"
  LIMACTL=$(command -v limactl) || die "limactl not found"
  dir=$(cd "$(dirname "$0")" && pwd -P)
  case $dir/ in
    "$HOME"/*) die "$VM_USER cannot read $dir. Run the copy in /Users/Shared/agent-vm." ;;
  esac
  [ -f "$dir/dev.yaml" ] || die "no dev.yaml in $dir"
  cd "$dir"

  # Ask for everything before deleting anything.
  if [ -z "${BOT:-}" ]; then
    read -r -p "Bot GitHub username: " BOT
  fi
  [[ $BOT =~ ^[A-Za-z0-9-]+$ ]] || die "bad username: $BOT"
  if [ -z "${BOT_EMAIL:-}" ]; then
    id=$(curl -fsS -m 30 "https://api.github.com/users/$BOT" |
      sed -n 's/^ *"id": *\([0-9]*\),.*/\1/p') || die "could not look up $BOT on GitHub"
    [ -n "$id" ] || die "no account ID for $BOT"
    BOT_EMAIL="$id+$BOT@users.noreply.github.com"
  fi
  echo "Commits will use: $BOT <$BOT_EMAIL>"
  [[ $BOT_EMAIL =~ ^[A-Za-z0-9.+_-]+(\[bot\])?@[A-Za-z0-9.-]+$ ]] || die "bad email: $BOT_EMAIL"

  # Ask every question before changing anything.
  confirm "Updating $dir with git pull." || die "stopped, nothing changed"

  # Test for the folder, so that a half-built VM counts.
  if sudo -u "$VM_USER" test -e "$VM_DIR"; then
    has_vm=1
    confirm "Deleting VM '$VM_NAME', including anything in it you have not pushed or fetched." ||
      die "stopped, nothing changed"
  fi

  if ssh-keygen -F "$SSH_HOST" -f "$KNOWN_HOSTS" >/dev/null 2>&1; then
    has_key=1
    confirm "Removing the host key for $SSH_HOST from $KNOWN_HOSTS." ||
      die "stopped, nothing changed"
  fi

  # A failed pull stops here, with the old VM still in place.
  git -C "$dir" pull --ff-only
  echo "Building from: $(git -C "$dir" log --oneline -1)"

  if [ "$has_vm" = 1 ]; then
    vm delete -f "$VM_NAME"
    ! sudo -u "$VM_USER" test -e "$VM_DIR" || die "$VM_DIR is still there. Move it away, then run this again."
  fi

  if [ "$has_key" = 1 ]; then
    ssh-keygen -R "$SSH_HOST" -f "$KNOWN_HOSTS"
  fi

  vm start --tty=false --timeout=30m --name="$VM_NAME" \
    --set ".param.BOT=\"$BOT\" | .param.BOT_EMAIL=\"$BOT_EMAIL\"" \
    ./dev.yaml || die "the build failed. Run this script again to start over."

  cat <<EOF

Built. Before README.md step 8, delete the old VM's SSH key from GitHub.
Sign in as $BOT: https://github.com/settings/keys
Next: ssh lima-dev, then steps 7 and 8.
EOF
}

# main is parsed in full before it runs, so git pull can replace this file.
main "$@"; exit
