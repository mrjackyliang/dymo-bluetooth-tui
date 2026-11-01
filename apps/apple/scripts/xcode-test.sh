#!/usr/bin/env bash
set -euo pipefail

# ============================
# Ivrato Xcode Test Runner
# ============================
#
# Wraps `xcodebuild` for the Ivrato app with the same destination, plan,
# build-only, and single-test interface used by the other CBN Ventures Apple
# projects. Run with `--help` for the option list or `--list` to discover
# available destinations.
#
# Usage:
#   ./apps/apple/scripts/xcode-test.sh [options]

# ============================
# Configuration
# ============================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APPLE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

PROJECT="${APPLE_DIR}/Ivrato.xcodeproj"
SCHEME="Ivrato"
PLAN_UNIT="Ivrato-Unit"
PLAN_MACOS_UNIT="Ivrato-MacOS-Unit"
PLAN_SCREENSHOTS="Ivrato-Screenshots"

# Regexes matching CoreSimulator UUIDs and physical-device identifiers from
# "devicectl list devices".
UDID_REGEX='^([A-F0-9]{8}-[A-F0-9]{16}|[A-F0-9]{8}-[A-F0-9]{4}-[A-F0-9]{4}-[A-F0-9]{4}-[A-F0-9]{12})$'
UDID_GREP='[A-F0-9]{8}-[A-F0-9]{16}|[A-F0-9]{8}-[A-F0-9]{4}-[A-F0-9]{4}-[A-F0-9]{4}-[A-F0-9]{12}'

# ============================
# Helpers
# ============================

show_help() {
  cat <<HELP
Ivrato Xcode Test Runner

Usage: ${0##*/} [options]

Options:
  -h, --help                   Show this help and exit.
  -l, --list                   List available simulators and attached devices.
  -s, --simulator [NAME]       Run on a simulator. Without NAME, prefer a booted
                               iPhone and otherwise use the first available iPhone.
  -m, --macos                  Build for macOS native. Pass --test-on-host to
                               execute the macOS unit plan on the host.
      --test-on-host           When combined with --macos, run tests instead of
                               performing the default build-only verification.
  -d, --device UDID|NAME       Run on an attached physical device. Value is
                               required: either its devicectl identifier or a
                               case-insensitive substring of its device name.
  -p, --plan PLAN              Select a test plan. Defaults: "${PLAN_UNIT}" for
                               simulator/device and "${PLAN_MACOS_UNIT}" for Mac.
                               Use "${PLAN_SCREENSHOTS}" for UI tests.
  -t, --test NAME              Restrict execution to one test identifier.
      --build-only             Build without running tests.
  -v, --verbose                Stream full xcodebuild output. Default: summary.

Examples:
  # Unit tests on the default simulator.
  ${0##*/}

  # See available simulators and physical devices.
  ${0##*/} --list

  # UI workflow tests on the default simulator.
  ${0##*/} --plan ${PLAN_SCREENSHOTS}

  # Build the native macOS app without launching a test host.
  ${0##*/} --macos

  # Run macOS unit tests on the host.
  ${0##*/} --macos --test-on-host

  # Run UI workflow tests in the native macOS app.
  ${0##*/} --macos --test-on-host --plan ${PLAN_SCREENSHOTS}

  # Run tests on an attached iPhone selected by name.
  ${0##*/} --device "Jacky's iPhone"
HELP
}

die() {
  echo "error: $*" >&2
  exit 1
}

list_devices() {
  echo "=== Simulators ==="
  xcrun simctl list devices available 2>/dev/null \
    | grep -E "iPhone |iPad " \
    | sed 's/^[[:space:]]*/  /' \
    || echo "  (none)"

  echo
  echo "=== Physical devices (available) ==="
  local devicectl_output
  devicectl_output="$(xcrun devicectl list devices 2>/dev/null || true)"

  local available_lines
  available_lines="$(echo "${devicectl_output}" | awk '/available/ {print "  " $0}' || true)"

  if [[ -z "${available_lines}" ]]; then
    echo "  (none)"
  else
    echo "${available_lines}"
  fi
}

resolve_device_udid() {
  local query="$1"

  if [[ "${query}" =~ ${UDID_REGEX} ]]; then
    echo "${query}"
    return 0
  fi

  local devicectl_output
  devicectl_output="$(xcrun devicectl list devices 2>/dev/null || true)"

  local matched_line
  matched_line="$(echo "${devicectl_output}" \
    | awk -v query="${query}" 'tolower($0) ~ tolower(query) && /available/ {print; exit}')"

  if [[ -z "${matched_line}" ]]; then
    return 1
  fi

  local udid
  udid="$(echo "${matched_line}" | grep -oE "${UDID_GREP}" | head -1)"

  if [[ -z "${udid}" ]]; then
    return 1
  fi

  echo "${udid}"
}

resolve_simulator_name() {
  local simulator_output
  simulator_output="$(xcrun simctl list devices available 2>/dev/null || true)"

  local simulator_name
  simulator_name="$(printf '%s\n' "${simulator_output}" | awk '
    /^[[:space:]]+iPhone .* \(Booted\)[[:space:]]*$/ {
      line = $0
      sub(/^[[:space:]]+/, "", line)
      sub(/[[:space:]]+\([0-9A-Fa-f-]+\)[[:space:]]+\(Booted\)[[:space:]]*$/, "", line)
      print line
      exit
    }
  ')"

  if [[ -z "${simulator_name}" ]]; then
    simulator_name="$(printf '%s\n' "${simulator_output}" | awk '
      /^[[:space:]]+iPhone / {
        line = $0
        sub(/^[[:space:]]+/, "", line)
        sub(/[[:space:]]+\([0-9A-Fa-f-]+\)[[:space:]]+\([^)]*\)[[:space:]]*$/, "", line)
        print line
        exit
      }
    ')"
  fi

  if [[ -z "${simulator_name}" ]]; then
    return 1
  fi

  echo "${simulator_name}"
}

# ============================
# Argument Parsing
# ============================

parse_args() {
  mode=""
  simulator_name=""
  device_query=""
  plan=""
  only_test=""
  build_only=0
  verbose=0
  test_on_host=0

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -h|--help)
        show_help
        exit 0
        ;;

      -l|--list)
        list_devices
        exit 0
        ;;

      -s|--simulator)
        mode="simulator"
        if [[ $# -gt 1 && ! "$2" =~ ^- ]]; then
          simulator_name="$2"
          shift
        fi
        shift
        ;;

      -m|--macos)
        mode="macos"
        shift
        ;;

      --test-on-host)
        test_on_host=1
        shift
        ;;

      -d|--device)
        mode="device"
        if [[ $# -lt 2 || "$2" =~ ^- ]]; then
          die "--device requires a UDID or name — run \"${0##*/} --list\" to see options"
        fi
        device_query="$2"
        shift 2
        ;;

      -p|--plan)
        [[ $# -lt 2 ]] && die "--plan requires an argument"
        plan="$2"
        shift 2
        ;;

      -t|--test)
        [[ $# -lt 2 ]] && die "--test requires an argument"
        only_test="$2"
        shift 2
        ;;

      --build-only)
        build_only=1
        shift
        ;;

      -v|--verbose)
        verbose=1
        shift
        ;;

      *)
        die "unknown argument: \"$1\" — try --help"
        ;;
    esac
  done

  if [[ -z "${mode}" ]]; then
    mode="simulator"
  fi

  if [[ -z "${plan}" ]]; then
    case "${mode}" in
      "macos")
        plan="${PLAN_MACOS_UNIT}"
        ;;

      "simulator"|"device")
        plan="${PLAN_UNIT}"
        ;;

      *)
        die "internal: invalid mode \"${mode}\""
        ;;
    esac
  fi

  if [[ "${mode}" == "macos" && "${test_on_host}" -eq 0 ]]; then
    build_only=1
  fi
}

# ============================
# Main
# ============================

main() {
  parse_args "$@"

  if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "Skipping Apple tests: Xcode requires macOS."
    return
  fi

  if [[ ! -d "${PROJECT}" ]]; then
    die "project not found at \"${PROJECT}\""
  fi

  local destination
  case "${mode}" in
    "simulator")
      if [[ -z "${simulator_name}" ]]; then
        if ! simulator_name="$(resolve_simulator_name)"; then
          die "no available iPhone simulator was found — use \"${0##*/} --list\" to inspect destinations"
        fi
      fi

      destination="platform=iOS Simulator,name=${simulator_name}"
      ;;

    "macos")
      destination="platform=macOS"
      ;;

    "device")
      local udid
      if ! udid="$(resolve_device_udid "${device_query}")"; then
        die "no attached iPhone matches \"${device_query}\" — use --list to see devices"
      fi

      destination="platform=iOS,id=${udid}"
      ;;

    *)
      die "internal: invalid mode \"${mode}\""
      ;;
  esac

  local command=(xcodebuild)
  local derived_data_path

  if [[ "${mode}" == "macos" ]]; then
    derived_data_path="${APPLE_DIR}/build/DerivedDataSigned"
  else
    derived_data_path="${APPLE_DIR}/build/DerivedDataTests-${mode}-${plan}"
  fi

  if [[ "${build_only}" -eq 1 ]]; then
    command+=("build")
  else
    command+=("test")
  fi

  command+=(
    "-project" "${PROJECT}"
    "-scheme" "${SCHEME}"
    "-destination" "${destination}"
    "-derivedDataPath" "${derived_data_path}"
    "-allowProvisioningUpdates"
  )

  if [[ "${build_only}" -eq 0 ]]; then
    command+=(
      "-testPlan" "${plan}"
      "-collect-test-diagnostics" "never"
    )
  fi

  if [[ -n "${only_test}" ]]; then
    command+=("-only-testing:${only_test}")
  fi

  echo "▸ mode:        ${mode}"
  echo "▸ destination: ${destination}"
  if [[ "${build_only}" -eq 0 ]]; then
    echo "▸ plan:        ${plan}"
  fi
  if [[ -n "${only_test}" ]]; then
    echo "▸ only:        ${only_test}"
  fi
  echo

  if [[ "${verbose}" -eq 1 ]]; then
    "${command[@]}"
    return
  fi

  local log_file
  log_file="$(mktemp -t ivrato-test-XXXXXX)"
  trap "rm -f '${log_file}'" EXIT

  local exit_code=0
  "${command[@]}" > "${log_file}" 2>&1 || exit_code=$?

  grep -E "Executed [1-9][0-9]* tests?|Test run with [1-9][0-9]* tests? in [1-9][0-9]* suites? (passed|failed)|Test [Cc]ase '.*' (passed|failed)|Test Suite '[^']+' (passed|failed)|\\*\\* (TEST|BUILD) (SUCCEEDED|FAILED)|error:" \
    "${log_file}" \
    || true

  if [[ "${build_only}" -eq 0 ]] \
    && ! grep -Eq "Executed [1-9][0-9]* tests?|Test run with [1-9][0-9]* tests? in [1-9][0-9]* suites? (passed|failed)|Test [Cc]ase '.*' (passed|failed)" "${log_file}"; then
    echo
    echo "xcodebuild reported success but did not execute any tests." >&2
    exit_code=1
  fi

  if [[ "${exit_code}" -ne 0 ]]; then
    echo
    echo "xcodebuild exited with ${exit_code}. Re-run with --verbose for full output." >&2
    tail -120 "${log_file}" >&2
  fi

  exit "${exit_code}"
}

main "$@"
