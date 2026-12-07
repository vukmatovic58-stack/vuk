#!/usr/bin/env bash
# Echo Sculptor - live sync helper (macOS / Linux)
# Pulls this repo every 4s so Roblox Studio's Script Sync (pointed at sync/)
# picks up every change with no copy-paste. Ctrl+C to stop.
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root" || exit 1
if [ ! -d .git ]; then
  echo "This is not a git clone. Clone the repo first:"
  echo "  git clone <repo-url> ~/EchoSculptor"
  exit 1
fi
echo
echo "  ECHO SCULPTOR - live sync"
echo "  repo:   $root"
echo "  folder: $root/sync  (point Script Sync at this)"
echo "  watching for new commits every 4s. Ctrl+C to stop."
echo
last="$(git rev-parse HEAD 2>/dev/null || echo none)"
echo "  on ${last:0:7}"
while true; do
  git pull --rebase --autostash --quiet >/dev/null 2>&1
  now="$(git rev-parse HEAD 2>/dev/null || echo none)"
  if [ "$now" != "$last" ]; then
    echo "[$(date +%H:%M:%S)] synced ${now:0:7}  $(git log -1 --pretty=%s 2>/dev/null)"
    last="$now"
  fi
  sleep 4
done
