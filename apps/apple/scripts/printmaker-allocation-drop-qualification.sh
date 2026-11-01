#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIRECTORY="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APPLE_DIRECTORY="$(cd "${SCRIPT_DIRECTORY}/.." && pwd)"
REPOSITORY_DIRECTORY="$(cd "${APPLE_DIRECTORY}/../.." && pwd)"
APP_PATH="${APPLE_DIRECTORY}/build/DerivedDataPrintMakerQualification/Build/Products/Debug/Ivrato.app"
EXECUTABLE_PATH="${APP_PATH}/Contents/MacOS/Ivrato"
DEBUG_LIBRARY_PATH="${APP_PATH}/Contents/MacOS/Ivrato.debug.dylib"
PROCESS_PATTERN="/Ivrato.app/Contents/MacOS/Ivrato"
QUALIFICATION_MODE="${IVRATO_PRINTMAKER_QUALIFICATION_MODE:-allocation-drop}"
OUTPUT_PATH="${TMPDIR:-/tmp}/ivrato-printmaker-${QUALIFICATION_MODE}.log"
RESULT_PATH="${TMPDIR:-/tmp}/ivrato-printmaker-${QUALIFICATION_MODE}.result"

main() {
  cd "${REPOSITORY_DIRECTORY}"
  npm run bindings:build --workspace ivrato-package-engine
  npm run qualification:bindings:swift --workspace ivrato-package-engine

  IVRATO_INCLUDE_RUST_ENGINE=1 "${SCRIPT_DIRECTORY}/xcode-build.sh" macos

  codesign --verify --deep --strict "${APP_PATH}"

  local dynamic_dependencies
  dynamic_dependencies="$(otool -L "${EXECUTABLE_PATH}")"
  if [[ -f "${DEBUG_LIBRARY_PATH}" ]]; then
    dynamic_dependencies+="$(otool -L "${DEBUG_LIBRARY_PATH}")"
  fi
  if [[ "${dynamic_dependencies}" == *"libivrato_engine_ffi"* ]]; then
    printf "error: qualification app depends on an external Rust dynamic library\n" >&2
    exit 1
  fi

  local executable_symbols
  if [[ -f "${DEBUG_LIBRARY_PATH}" ]]; then
    executable_symbols="$(nm -gU "${DEBUG_LIBRARY_PATH}")"
  else
    executable_symbols="$(nm -gU "${EXECUTABLE_PATH}")"
  fi
  if [[ "${executable_symbols}" != *"printmakerGattProfile"* ]]; then
    printf "error: signed qualification app does not contain the Rust PrintMaker engine\n" >&2
    exit 1
  fi

  pkill -f "${PROCESS_PATTERN}" 2>/dev/null || true
  sleep 0.5
  : > "${OUTPUT_PATH}"
  rm -f "${RESULT_PATH}"

  nohup env \
    IVRATO_PRINTMAKER_HARDWARE_PROBE="${QUALIFICATION_MODE}" \
    IVRATO_PRINTMAKER_QUALIFICATION_RESULT_PATH="${RESULT_PATH}" \
    "${EXECUTABLE_PATH}" \
    --ivrato-printmaker-hardware-probe="${QUALIFICATION_MODE}" \
    > "${OUTPUT_PATH}" 2>&1 &

  local launched_process_identifier="$!"
  local attempt
  for attempt in 1 2 3 4 5 6 7 8 9 10; do
    local process_identifiers
    process_identifiers="$(pgrep -f "${EXECUTABLE_PATH}" || true)"

    local process_count
    process_count="$(printf '%s\n' "${process_identifiers}" | awk \
      'NF { count += 1 } END { print count + 0 }')"

    if [[ "${process_count}" -eq 1 ]]; then
      printf "Signed PrintMaker %s qualifier launched (PID %s).\n" \
        "${QUALIFICATION_MODE}" "${launched_process_identifier}"
      printf "Result log: %s\n" "${OUTPUT_PATH}"
      printf "Result evidence: %s\n" "${RESULT_PATH}"
      return 0
    fi

    if [[ "${process_count}" -gt 1 ]]; then
      printf "error: duplicate Ivrato processes detected: %s\n" \
        "${process_identifiers}" >&2
      exit 1
    fi

    sleep 0.5
  done

  printf "error: the signed qualification app did not launch\n" >&2
  exit 1
}

main "$@"
