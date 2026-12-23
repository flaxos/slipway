#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

# Translate top-level `--low` before `--` into Godot's Compatibility renderer flag plus the user flag
# so tests and players can launch the Compatibility "Low" preset cleanly without an override.cfg.
engine_args=()
user_args=()
seen_sep=0
want_low=0
for arg in "$@"; do
  if [ "$arg" = "--" ]; then
    seen_sep=1
    continue
  fi
  if [ "$seen_sep" -eq 0 ] && [ "$arg" = "--low" ]; then
    want_low=1
    continue
  fi
  if [ "$seen_sep" -eq 0 ]; then
    engine_args+=("$arg")
  else
    if [ "$arg" = "--low" ]; then
      want_low=1
    fi
    user_args+=("$arg")
  fi
done

if [ "$want_low" -eq 1 ]; then
  engine_args+=("--rendering-method" "gl_compatibility")
  has_low_user=0
  for u in "${user_args[@]:-}"; do
    if [ "$u" = "--low" ]; then
      has_low_user=1
    fi
  done
  if [ "$has_low_user" -eq 0 ]; then
    user_args+=("--low")
  fi
fi

if [ "${#user_args[@]}" -gt 0 ]; then
  exec godot --path "$PWD" "${engine_args[@]}" -- "${user_args[@]}"
else
  exec godot --path "$PWD" "${engine_args[@]}"
fi
