#!/bin/bash
# Send one secret bundle from the Mac to the VM without it passing through the agent's chat.
# Usage: pbpaste | ./send-secret.sh NAME
#        ./send-secret.sh NAME        (paste the bundle, then press Ctrl-D)
# The bundle is text with at least one KEY=value line. Other lines are kept and ignored by readers.
# The bundle is stored as ~/.config/agent-secrets/NAME in the VM, mode 600.
# An existing file with that name is replaced.
# AGENT_HOST sets the SSH host. The default is lima-dev.
# See secret-sharing.md.
set -euo pipefail

HOST=${AGENT_HOST:-lima-dev}

die() {
  echo "send-secret: $*" >&2
  exit 1
}

[ $# -eq 1 ] || die "usage: pbpaste | $0 NAME"
NAME=$1
[[ $NAME =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || die "NAME may use letters, digits, '.', '_' and '-', and must start with a letter or digit"

if [ -t 0 ]; then
  echo "Paste the secret bundle, then press Ctrl-D on an empty line. Nothing is echoed." >&2
  trap 'stty echo' EXIT
  stty -echo
fi
DATA=$(cat)
[ -z "$DATA" ] && die "nothing on stdin, nothing sent"

# Show key names only, never values.
KEYS=$(printf '%s\n' "$DATA" | sed -n 's/^\([A-Z][A-Z0-9_]*\)=.*/\1/p' | tr '\n' ' ')
[ -n "$KEYS" ] || die "no KEY=value lines found, nothing sent (see secret-sharing.md for the format)"

# NAME is validated above, so it is safe inside the remote command.
printf '%s\n' "$DATA" | ssh "$HOST" \
  "umask 077 && mkdir -p -m 700 ~/.config/agent-secrets && cat > ~/.config/agent-secrets/.$NAME.tmp && mv ~/.config/agent-secrets/.$NAME.tmp ~/.config/agent-secrets/$NAME"

echo "Sent '$NAME' to $HOST:~/.config/agent-secrets/$NAME. Keys: $KEYS" >&2
