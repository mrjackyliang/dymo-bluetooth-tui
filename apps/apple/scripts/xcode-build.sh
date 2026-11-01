#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_BUNDLE_IDENTIFIER="io.cbnventures.ivrato"
DEVELOPMENT_TEAM_IDENTIFIER="Y58J7FNYVC"

main() {
  local apple_directory
  apple_directory="$(cd "${SCRIPT_DIR}/.." && pwd)"

  local destination
  local derived_data_path
  local product_directory
  local -a additional_build_settings=()

  case "${1:-}" in
    ios)
      destination="generic/platform=iOS Simulator"
      derived_data_path="${apple_directory}/build/DerivedDataSimulator"
      product_directory="${derived_data_path}/Build/Products/Debug-iphonesimulator"
      ;;
    macos)
      destination="generic/platform=macOS"
      derived_data_path="${apple_directory}/build/DerivedDataSigned"
      product_directory="${derived_data_path}/Build/Products/Debug"

      if [[ "${IVRATO_INCLUDE_RUST_ENGINE:-0}" == "1" ]]; then
        local repository_directory
        repository_directory="$(cd "${apple_directory}/../.." && pwd)"

        local generated_engine_directory
        generated_engine_directory="${repository_directory}/packages/IvratoCore/build/qualification/IvratoEngine"

        destination="platform=macOS,arch=$(uname -m)"
        derived_data_path="${apple_directory}/build/DerivedDataPrintMakerQualification"
        product_directory="${derived_data_path}/Build/Products/Debug"
        additional_build_settings+=(
          "OTHER_SWIFT_FLAGS=\$(inherited) -Xcc -fmodule-map-file=${generated_engine_directory}/IvratoEngineFFI.modulemap -Xcc -I${generated_engine_directory}"
          "IVRATO_PRINTMAKER_QUALIFICATION_MODE=${IVRATO_PRINTMAKER_QUALIFICATION_MODE:-allocation-drop}"
        )
      fi
      ;;
    *)
      printf "Usage: %s ios|macos\n" "${0##*/}" >&2
      exit 2
      ;;
  esac

  xcodebuild \
    -quiet \
    -project "${apple_directory}/Ivrato.xcodeproj" \
    -scheme Ivrato \
    -configuration Debug \
    -destination "${destination}" \
    -derivedDataPath "${derived_data_path}" \
    -allowProvisioningUpdates \
    "${additional_build_settings[@]}" \
    build

  local app_path="${product_directory}/Ivrato.app"
  if [[ ! -d "${app_path}" ]]; then
    printf "error: expected app bundle at %s\n" "${app_path}" >&2
    exit 1
  fi

  codesign --verify --deep --strict "${app_path}"

  if [[ "${1}" == "macos" ]]; then
    local signature_metadata
    signature_metadata="$(codesign -dv --verbose=4 "${app_path}" 2>&1)"

    local bundle_identifier
    bundle_identifier="$(printf '%s\n' "${signature_metadata}" | awk -F= '$1 == "Identifier" { print $2; exit }')"

    local team_identifier
    team_identifier="$(printf '%s\n' "${signature_metadata}" | awk -F= '$1 == "TeamIdentifier" { print $2; exit }')"

    if [[ "${bundle_identifier}" != "${APP_BUNDLE_IDENTIFIER}" ]]; then
      printf "error: expected bundle identifier %s, got %s\n" \
        "${APP_BUNDLE_IDENTIFIER}" "${bundle_identifier}" >&2
      exit 1
    fi

    if [[ "${team_identifier}" != "${DEVELOPMENT_TEAM_IDENTIFIER}" ]]; then
      printf "error: expected development team %s, got %s\n" \
        "${DEVELOPMENT_TEAM_IDENTIFIER}" "${team_identifier:-none}" >&2
      exit 1
    fi
  fi
}

main "$@"
