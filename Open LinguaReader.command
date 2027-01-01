#!/bin/zsh
cd "$(dirname "$0")/web" || exit
if ! curl -fsS http://127.0.0.1:48731/scene.js 2>/dev/null | grep -q 'seed=34'; then
 python3 -m http.server 48731 --bind 127.0.0.1 &
 pid=$!
 sleep 1
 kill -0 $pid || exit 1
fi
open http://127.0.0.1:48731/
if [[ -n "$pid" ]]; then wait $pid; fi
