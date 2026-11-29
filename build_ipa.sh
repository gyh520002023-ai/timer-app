#!/bin/bash
# 一键产出未签名 ipa。必须在装有 Xcode 的 macOS 上运行。
# 用法：./build_ipa.sh [Debug|Release]   默认 Release
set -euo pipefail
cd "$(dirname "$0")"

TARGET="TimerApp"
CONFIG="${1:-Release}"
BUILD_DIR="build"
PRODUCTS="${BUILD_DIR}/DerivedData/Build/Products/${CONFIG}-iphoneos"
OUT_DIR="${BUILD_DIR}/ipa"

if ! command -v xcodebuild >/dev/null 2>&1; then
	echo "错误：找不到 xcodebuild。请在装有 Xcode 的 macOS 上运行本脚本。"
	exit 1
fi

rm -rf "${BUILD_DIR}"
mkdir -p "${OUT_DIR}/Payload"

echo "==> 编译 ${TARGET} (${CONFIG}, iphoneos, 不签名)"
xcodebuild \
	-project "${TARGET}.xcodeproj" \
	-scheme "${TARGET}" \
	-configuration "${CONFIG}" \
	-sdk iphoneos \
	-derivedDataPath "${BUILD_DIR}/DerivedData" \
	CODE_SIGNING_ALLOWED=NO \
	CODE_SIGNING_REQUIRED=NO \
	CODE_SIGN_IDENTITY="" \
	build

APP_PATH="$(find "${PRODUCTS}" -maxdepth 1 -type d -name '*.app' -print -quit)"
if [ -z "${APP_PATH}" ]; then
	echo "错误：没有在 ${PRODUCTS} 找到 .app"
	exit 1
fi

echo "==> 打包 Payload"
cp -R "${APP_PATH}" "${OUT_DIR}/Payload/"
(cd "${OUT_DIR}" && zip -qry "${TARGET}-unsigned.ipa" Payload)

IPA="${OUT_DIR}/${TARGET}-unsigned.ipa"

echo
echo "==> 产物校验"
echo "路径: ${IPA}"
echo "大小: $(du -h "${IPA}" | cut -f1)"
unzip -l "${IPA}" | head -n 12

APP_NAME="$(basename "${APP_PATH}")"
BIN="${OUT_DIR}/Payload/${APP_NAME}/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "${OUT_DIR}/Payload/${APP_NAME}/Info.plist" 2>/dev/null || echo "${TARGET}")"
echo
echo "可执行文件: ${BIN}"
file "${BIN}" || true
echo "Bundle ID : $(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "${OUT_DIR}/Payload/${APP_NAME}/Info.plist" 2>/dev/null || echo '读取失败')"

echo
echo "完成。注意：此包未签名，无法直接安装到普通 iPhone。"
echo "  - TrollStore / 越狱设备可直接安装"
echo "  - 其他情况需用 Sideloadly 等工具重签名后再装"
