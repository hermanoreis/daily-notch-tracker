#!/usr/bin/env bash
#
# Build DailyNotch using Swift Package Manager (Command Line Tools, no Xcode required),
# assemble a runnable DailyNotch.app bundle with localizations and app icon, and launch it.
#
# Usage:
#   ./scripts/build-local.sh          # debug build + launch
#   ./scripts/build-local.sh release  # release build + launch
#   ./scripts/build-local.sh --no-run # debug build only
#
set -euo pipefail

CONFIG="debug"
LAUNCH=true
for arg in "$@"; do
  case "$arg" in
    release) CONFIG="release" ;;
    debug) CONFIG="debug" ;;
    --no-run) LAUNCH=false ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="DailyNotch"
BUNDLE_ID="com.hermanoreis.DailyNotch"
VERSION="1.0.0"
BUILD_NUM="1"
APP_DIR="${PROJECT_DIR}/build/local/${APP_NAME}.app"
CONTENTS="${APP_DIR}/Contents"
MACOS_DIR="${CONTENTS}/MacOS"
RES_DIR="${CONTENTS}/Resources"

echo "-> Building ${APP_NAME} (${CONFIG}) via swift build..."
cd "${PROJECT_DIR}"

# When building with Command Line Tools only (no Xcode.app), macOS 27+ SDK requires
# the Xcode-only SwiftUIMacros plugin. Automatically fall back to MacOSX26.5.sdk if present.
if [[ -z "${SDKROOT:-}" && ! -d "/Applications/Xcode.app" ]]; then
  CLT_SDK_26="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
  if [[ -d "${CLT_SDK_26}" ]]; then
    export SDKROOT="${CLT_SDK_26}"
    echo "   (using ${SDKROOT})"
  fi
fi

swift build -c "${CONFIG}"
BIN_PATH="$(swift build -c "${CONFIG}" --show-bin-path)/${APP_NAME}"

if [[ ! -x "${BIN_PATH}" ]]; then
  echo "ERROR: Built binary not found at ${BIN_PATH}" >&2
  exit 1
fi

echo "-> Assembling ${APP_DIR}..."
rm -rf "${APP_DIR}"
mkdir -p "${MACOS_DIR}" "${RES_DIR}"
cp "${BIN_PATH}" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"

# Render Info.plist from template with concrete values and AppIcon entry.
python3 - "${PROJECT_DIR}/DailyNotch/Info.plist" "${CONTENTS}/Info.plist" "${APP_NAME}" "${BUNDLE_ID}" "${VERSION}" "${BUILD_NUM}" <<'PY'
import sys
from pathlib import Path

src_path, dst_path, app_name, bundle_id, version, build_num = sys.argv[1:7]
src = Path(src_path).read_text(encoding="utf-8")
replacements = {
    "$(EXECUTABLE_NAME)": app_name,
    "$(PRODUCT_BUNDLE_IDENTIFIER)": bundle_id,
    "$(PRODUCT_NAME)": app_name,
    "$(MARKETING_VERSION)": version,
    "$(CURRENT_PROJECT_VERSION)": build_num,
    "$(MACOSX_DEPLOYMENT_TARGET)": "14.0",
}
for k, v in replacements.items():
    src = src.replace(k, v)
if "CFBundleIconFile" not in src:
    src = src.replace("</dict>", "    <key>CFBundleIconFile</key>\n    <string>AppIcon</string>\n</dict>")
Path(dst_path).write_text(src, encoding="utf-8")
PY

# Compile Localizable.xcstrings into binary plist .lproj/Localizable.strings (same format Xcode produces).
python3 - "${PROJECT_DIR}/DailyNotch/Localizable.xcstrings" "${RES_DIR}" <<'PY'
import json, plistlib, sys
from pathlib import Path

xcstrings = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
res_dir = Path(sys.argv[2])

langs = {"en": {}, "pt-BR": {}}
for key, entry in xcstrings.get("strings", {}).items():
    en = entry.get("localizations", {}).get("en", {}).get("stringUnit", {}).get("value")
    pt = entry.get("localizations", {}).get("pt-BR", {}).get("stringUnit", {}).get("value")
    langs["en"][key] = en if en is not None else key
    langs["pt-BR"][key] = pt if pt is not None else (en if en is not None else key)

for lang, table in langs.items():
    out = res_dir / f"{lang}.lproj"
    out.mkdir(parents=True, exist_ok=True)
    with (out / "Localizable.strings").open("wb") as f:
        plistlib.dump(table, f, fmt=plistlib.FMT_BINARY)
PY
plutil -lint "${RES_DIR}/en.lproj/Localizable.strings" "${RES_DIR}/pt-BR.lproj/Localizable.strings" >/dev/null

# Build AppIcon.icns from Assets.xcassets if iconutil is available.
if command -v iconutil >/dev/null 2>&1; then
  ICONSET_TMP="$(mktemp -d)/AppIcon.iconset"
  mkdir -p "${ICONSET_TMP}"
  ASSET_DIR="${PROJECT_DIR}/DailyNotch/Assets.xcassets/AppIcon.appiconset"
  cp "${ASSET_DIR}/icon_16.png" "${ICONSET_TMP}/icon_16x16.png" 2>/dev/null || true
  cp "${ASSET_DIR}/icon_32.png" "${ICONSET_TMP}/icon_16x16@2x.png" 2>/dev/null || true
  cp "${ASSET_DIR}/icon_32.png" "${ICONSET_TMP}/icon_32x32.png" 2>/dev/null || true
  cp "${ASSET_DIR}/icon_128.png" "${ICONSET_TMP}/icon_128x128.png" 2>/dev/null || true
  cp "${ASSET_DIR}/icon_128@2x.png" "${ICONSET_TMP}/icon_128x128@2x.png" 2>/dev/null || true
  cp "${ASSET_DIR}/icon_256.png" "${ICONSET_TMP}/icon_256x256.png" 2>/dev/null || true
  cp "${ASSET_DIR}/icon_512.png" "${ICONSET_TMP}/icon_256x256@2x.png" 2>/dev/null || true
  cp "${ASSET_DIR}/icon_512.png" "${ICONSET_TMP}/icon_512x512.png" 2>/dev/null || true
  iconutil -c icns "${ICONSET_TMP}" -o "${RES_DIR}/AppIcon.icns" 2>/dev/null || true
  rm -rf "$(dirname "${ICONSET_TMP}")"
fi

echo "-> Signing (ad-hoc)..."
codesign --force --sign - --entitlements "${PROJECT_DIR}/DailyNotch/DailyNotch.entitlements" "${APP_DIR}"

echo "OK: Built ${APP_DIR}"

if [[ "${LAUNCH}" == true ]]; then
  echo "-> Relaunching ${APP_NAME}..."
  pkill -x "${APP_NAME}" 2>/dev/null || true
  sleep 0.4
  open "${APP_DIR}"
  echo "OK: Running ${APP_DIR}"
  echo "   (menu-bar hourglass to open Tasks/Settings; hover the notch to expand)"
fi
