#!/bin/bash
# 把已有的 .app 目录打成未签名 ipa。macOS / Linux 都能跑，不需要 Xcode。
# 用法: ./repack.sh /path/to/YourApp.app [输出目录，默认 build/ipa]
set -euo pipefail

if [ $# -lt 1 ]; then
	echo "用法: $0 <YourApp.app 路径> [输出目录]"
	exit 1
fi

APP_PATH="${1%/}"
OUT_DIR="${2:-build/ipa}"

if [ ! -d "${APP_PATH}" ]; then
	echo "错误: 找不到目录 ${APP_PATH}"
	exit 1
fi

APP_NAME="$(basename "${APP_PATH}")"
INFO_PLIST="${APP_PATH}/Info.plist"

if [ ! -f "${INFO_PLIST}" ]; then
	echo "错误: ${APP_NAME} 里没有 Info.plist，不是合法的 .app"
	exit 1
fi

# 用 python 跨平台读 plist（二进制/XML 都支持），不依赖 plutil
read_plist() {
	python3 - "$INFO_PLIST" "$1" <<'PY'
import plistlib, sys
with open(sys.argv[1], 'rb') as f:
    d = plistlib.load(f)
print(d.get(sys.argv[2], ''))
PY
}

BUNDLE_ID="$(read_plist CFBundleIdentifier)"
EXEC_NAME="$(read_plist CFBundleExecutable)"
MIN_OS="$(read_plist MinimumOSVersion)"

if [ -z "${BUNDLE_ID}" ] || [ -z "${EXEC_NAME}" ]; then
	echo "错误: Info.plist 缺少 CFBundleIdentifier 或 CFBundleExecutable"
	exit 1
fi

if [ ! -f "${APP_PATH}/${EXEC_NAME}" ]; then
	echo "错误: 找不到可执行文件 ${APP_NAME}/${EXEC_NAME}（Info.plist 声明了但文件缺失）"
	exit 1
fi

rm -rf "${OUT_DIR}"
mkdir -p "${OUT_DIR}/Payload"
cp -R "${APP_PATH}" "${OUT_DIR}/Payload/"

BASE_NAME="${BUNDLE_ID##*.}"
IPA="${OUT_DIR}/${BASE_NAME}-unsigned.ipa"
(cd "${OUT_DIR}" && zip -qry "${BASE_NAME}-unsigned.ipa" Payload)

echo "Bundle ID : ${BUNDLE_ID}"
echo "可执行文件: ${EXEC_NAME}"
echo "最低系统  : ${MIN_OS:-未声明}"
echo "架构      : $(file -b "${APP_PATH}/${EXEC_NAME}" | cut -c1-80)"
echo "产物      : ${IPA}  ($(du -h "${IPA}" | cut -f1))"
echo
unzip -l "${IPA}" | head -n 15
echo
echo "提示: 有 _CodeSignature 目录的包是已签名的，重打包后签名会失效；"
echo "     若只是解包分析，直接用 unzip 即可，不必走本脚本。"
