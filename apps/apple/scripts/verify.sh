#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

main() {
  local action="${1:-check}"

  if [[ "${action}" == "check" ]]; then
    xcodegen generate
    "${SCRIPT_DIR}/xcode-test.sh" --macos --test-on-host
  elif [[ "${action}" != "build" ]]; then
    echo "Unknown Apple verification action: ${action}." >&2
    return 1
  fi

  "${SCRIPT_DIR}/xcode-build.sh" ios
  "${SCRIPT_DIR}/xcode-build.sh" macos
}

main "$@"
