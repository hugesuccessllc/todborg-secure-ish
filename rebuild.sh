#!/bin/bash
# Delete the dev VM and build a new one (README.md, "Rebuild" and step 6).
# Run on the Mac as yourself, from the shared copy of this repo:
#   /Users/Shared/agent-vm/rebuild.sh
# BOT comes from the environment, or you are asked for it.
# BOT_EMAIL is built from the GitHub account ID unless you set it.
# Every change to your own files asks first.
set -euo pipefail

VM_USER=agentvm
VM_NAME=dev
SSH_HOST='[127.0.0.1]:60022'
KNOWN_HOSTS="$HOME/.ssh/known_hosts"

die() {
  echo "rebuild: $*" >&2
  exit 1
}

confirm() {
  local answer
  printf '\nAre you sure? %s [y/N] ' "$1"
  read -r answer || return 1
  [ "$answer" = y ] || [ "$answer" = Y ]
}

vm() {
  sudo -u "$VM_USER" -H "$LIMACTL" "$@"
}

main() {
  local dir names id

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

  if confirm "Update $dir with git pull."; then
    git -C "$dir" pull --ff-only
  fi
  echo "Building from: $(git -C "$dir" log --oneline -1)"

  names=$(vm list -q)
  if printf '%s\n' "$names" | grep -qx "$VM_NAME"; then
    confirm "Delete VM '$VM_NAME'. Everything in it that you have not pushed or fetched is lost." ||
      die "nothing deleted"
    vm delete -f "$VM_NAME"
  fi

  if ssh-keygen -F "$SSH_HOST" -f "$KNOWN_HOSTS" >/dev/null 2>&1; then
    if confirm "Remove the old host key for $SSH_HOST from $KNOWN_HOSTS."; then
      ssh-keygen -R "$SSH_HOST" -f "$KNOWN_HOSTS"
    else
      echo "Kept. ssh lima-dev will refuse to connect to the new VM."
    fi
  fi

  cat <<EOF

Delete the old VM's SSH key from GitHub now, before you upload the new one.
Sign in as $BOT: https://github.com/settings/keys
EOF
  read -r -p "Press Enter to build the VM. "

  vm start --tty=false --timeout=30m --name="$VM_NAME" \
    --set ".param.BOT=\"$BOT\" | .param.BOT_EMAIL=\"$BOT_EMAIL\"" \
    ./dev.yaml

  cat <<EOF

Built. Next: ssh lima-dev, then README.md steps 7 and 8.
EOF
}

# main is parsed in full before it runs, so git pull can replace this file.
main "$@"; exit
