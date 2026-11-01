#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APPLE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
APP_PATH="${APPLE_DIR}/build/DerivedDataSigned/Build/Products/Debug/Ivrato.app"
EXECUTABLE_PATH="${APP_PATH}/Contents/MacOS/Ivrato"
IVRATO_PROCESS_PATTERN="/Ivrato.app/Contents/MacOS/Ivrato"

main() {
  "${SCRIPT_DIR}/xcode-build.sh" macos

  # Every development launch uses the one signed build above. Stop stale
  # copies first so LaunchServices cannot leave two bundles owning the same
  # Bluetooth or USB device.
  pkill -f "${IVRATO_PROCESS_PATTERN}" 2>/dev/null || true
  sleep 0.5

  open -n "${APP_PATH}"

  local attempt
  for attempt in 1 2 3 4 5 6 7 8 9 10; do
    local process_identifiers
    process_identifiers="$(pgrep -f "${EXECUTABLE_PATH}" || true)"

    local process_count
    process_count="$(printf '%s\n' "${process_identifiers}" | awk 'NF { count += 1 } END { print count + 0 }')"

    if [[ "${process_count}" -eq 1 ]]; then
      printf "Ivrato launched from the signed build (PID %s).\n" "${process_identifiers}"
      return 0
    fi

    if [[ "${process_count}" -gt 1 ]]; then
      printf "error: duplicate Ivrato processes detected: %s\n" "${process_identifiers}" >&2
      exit 1
    fi

    sleep 0.5
  done

  printf "error: the signed Ivrato app did not launch\n" >&2
  exit 1
}

main "$@"
