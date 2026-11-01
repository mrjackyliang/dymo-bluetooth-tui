#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

main() {
  local prepare_only="false"
  if [[ "${1:-}" == "--prepare-only" ]]; then
    prepare_only="true"
    shift
  fi

  local timestamp
  timestamp="$(date -u "+%Y%m%dT%H%M%SZ")"

  local capture_root="${1:-/private/tmp/ivrato-z300-vendor-eject-${timestamp}}"
  local source_app="/Applications/Plustek/ePhoto Z300/ePhoto.app"
  local capture_app="${capture_root}/Ivrato-ePhoto-Capture.app"
  local capture_directory="${capture_root}/capture"
  local entitlements_path="${capture_root}/capture-entitlements.plist"
  local capture_script="${SCRIPT_DIR}/z300_vendor_eject_capture.py"

  mkdir -p "${capture_root}"
  mkdir -p "${capture_directory}"

  ditto "${source_app}" "${capture_app}"
  plutil -replace CFBundleIdentifier -string "io.cbnventures.ivrato.ephoto-capture" \
    "${capture_app}/Contents/Info.plist"
  plutil -replace CFBundleName -string "Ivrato ePhoto Capture" \
    "${capture_app}/Contents/Info.plist"
  plutil -replace CFBundleDisplayName -string "Ivrato ePhoto Capture" \
    "${capture_app}/Contents/Info.plist"

  cat > "${entitlements_path}" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.get-task-allow</key>
    <true/>
</dict>
</plist>
EOF

  codesign --force --deep --sign - --entitlements "${entitlements_path}" \
    "${capture_app}"
  codesign --verify --deep --strict "${capture_app}"

  export IVRATO_Z300_VENDOR_EJECT_CAPTURE_DIR="${capture_directory}"

  echo "Capture app: ${capture_app}"
  echo "Capture output: ${capture_directory}"
  echo "LLDB records host writes beginning at the official calibration eject tail."

  if [[ "${prepare_only}" == "true" ]]; then
    lldb -b \
      -o "target create '${capture_app}/Contents/MacOS/ePhoto'" \
      -o "command script import '${capture_script}'" \
      -o "breakpoint list" \
      -o "quit"
    return
  fi

  exec lldb \
    -o "target create '${capture_app}/Contents/MacOS/ePhoto'" \
    -o "command script import '${capture_script}'" \
    -o "run"
}

main "$@"
