#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# No launch, stress load, preferences changes or privileges. Run app manually.
SAMPLES="${1:-12}"
if [[ ! "$SAMPLES" =~ ^[0-9]{1,5}$ ]]; then
  echo 'Samples must be an integer from 1 to 17280.' >&2; exit 2
fi
SAMPLES="$((10#$SAMPLES))"
if (( SAMPLES < 1 || SAMPLES > 17280 )); then
  echo 'Samples must be an integer from 1 to 17280.' >&2; exit 2
fi
PID="$(pgrep -x ThermoBar || true)"
if [[ -z "$PID" ]]; then echo 'Launch dist/ThermoBar.app first.' >&2; exit 1; fi
if [[ "$PID" == *$'\n'* ]]; then echo 'Multiple ThermoBar processes: close duplicates before measuring.' >&2; exit 1; fi
echo 'Timestamp; PID; %CPU (ps estimate); RSS KiB; elapsed; cumulative CPU time'
for ((i=0;i<SAMPLES;i++)); do
  date -u +%FT%TZ
  ps -p "$PID" -o pid=,%cpu=,rss=,etime=,time=
  if (( i + 1 < SAMPLES )); then sleep 5; fi
done
