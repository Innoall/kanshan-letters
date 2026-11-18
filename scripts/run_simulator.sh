#!/usr/bin/env bash
set -euo pipefail

# This variable affects only this process and its children; xcode-select is untouched.
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
KANSHAN_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
KANSHAN_PROJECT="$KANSHAN_ROOT/Kanshan.xcodeproj"
KANSHAN_DERIVED_DATA="$KANSHAN_ROOT/.derivedData"
KANSHAN_DEVICE_NAME="Kanshan iPhone 15 Pro Max"
KANSHAN_DEVICE_TYPE="com.apple.CoreSimulator.SimDeviceType.iPhone-15-Pro-Max"
KANSHAN_BUNDLE_ID="com.kanshan.letters"
KANSHAN_BUILD_ONLY=false

usage() {
    cat <<'USAGE'
用法：bash scripts/run_simulator.sh [--build-only]
  默认：检查运行时，重用或创建看山专用 iPhone 15 Pro Max，构建并运行。
  --build-only：只构建模拟器 App，不创建、启动、安装或打开模拟器。
  可用 DEVELOPER_DIR 指向其他 Xcode；不会修改系统 xcode-select。
  可用 KANSHAN_API_BASE_URL 指定 App 服务端；启动时会重启 App 以加载配置。
USAGE
}

fail() {
    printf '错误：%s\n' "$*" >&2
    exit 1
}

for KANSHAN_ARGUMENT in "$@"; do
    case "$KANSHAN_ARGUMENT" in
        --build-only) KANSHAN_BUILD_ONLY=true ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; fail "未知参数：$KANSHAN_ARGUMENT" ;;
    esac
done

command -v python3 >/dev/null 2>&1 || fail "需要 Python 3 读取模拟器清单。"
[[ -d "$KANSHAN_PROJECT" ]] || fail "未找到 Kanshan.xcodeproj，请先运行 python3 scripts/generate_project.py。"
[[ -x "$DEVELOPER_DIR/usr/bin/xcodebuild" ]] || fail "未找到完整 Xcode；请设置正确的 DEVELOPER_DIR。"
xcrun --find simctl >/dev/null 2>&1 || fail "当前 Xcode 没有可用的 simctl。"

KANSHAN_TEMP="$(mktemp -d "${TMPDIR:-/tmp}/kanshan-simulator.XXXXXX")"
trap 'rm -rf -- "$KANSHAN_TEMP"' EXIT
xcrun simctl list runtimes --json > "$KANSHAN_TEMP/runtimes.json"
xcrun simctl list devices available --json > "$KANSHAN_TEMP/devices.json"

KANSHAN_SELECTION="$(python3 - "$KANSHAN_TEMP/runtimes.json" "$KANSHAN_TEMP/devices.json" "$KANSHAN_DEVICE_TYPE" "$KANSHAN_DEVICE_NAME" <<'PY'
import json
from pathlib import Path
import sys

runtimes_file, devices_file, device_type, device_name = sys.argv[1:]
runtimes = json.loads(Path(runtimes_file).read_text())["runtimes"]
devices = json.loads(Path(devices_file).read_text())["devices"]

def version(runtime):
    return tuple(int(part) for part in runtime.get("version", "0").split("."))

def normalized_name(name):
    return "".join(name.split()).casefold()

available = []
for runtime in runtimes:
    if not runtime.get("isAvailable", False):
        continue
    if not runtime.get("identifier", "").startswith("com.apple.CoreSimulator.SimRuntime.iOS-"):
        continue
    if version(runtime) < (17,):
        continue
    supported = {item["identifier"] for item in runtime.get("supportedDeviceTypes", [])}
    if supported and device_type not in supported:
        continue
    available.append(runtime)
if not available:
    sys.exit("没有支持 iPhone 15 Pro Max 的可用 iOS 17+ 运行时，请先在 Xcode 安装 iOS 模拟器运行时。")

reusable = []
for runtime in available:
    for device in devices.get(runtime["identifier"], []):
        if not device.get("isAvailable", False):
            continue
        if device.get("deviceTypeIdentifier") != device_type:
            continue
        if normalized_name(device.get("name", "")) != normalized_name(device_name):
            continue
        reusable.append((runtime, device))

if reusable:
    runtime, device = max(reusable, key=lambda item: (item[1].get("state") == "Booted", version(item[0])))
    device_id, state = device["udid"], device.get("state", "Shutdown")
else:
    runtime = max(available, key=version)
    device_id, state = "-", "Shutdown"
print("|".join((runtime["identifier"], runtime["name"], device_id, state)))
PY
)"
IFS='|' read -r KANSHAN_RUNTIME_ID KANSHAN_RUNTIME_NAME KANSHAN_DEVICE_ID KANSHAN_DEVICE_STATE <<< "$KANSHAN_SELECTION"

KANSHAN_DESTINATION='generic/platform=iOS Simulator'
if [[ "$KANSHAN_BUILD_ONLY" == false ]]; then
    if [[ "$KANSHAN_DEVICE_ID" == '-' ]]; then
        KANSHAN_DEVICE_ID="$(xcrun simctl create "$KANSHAN_DEVICE_NAME" "$KANSHAN_DEVICE_TYPE" "$KANSHAN_RUNTIME_ID")"
        printf '已创建 %s（%s）。\n' "$KANSHAN_DEVICE_NAME" "$KANSHAN_RUNTIME_NAME"
    else
        printf '使用已有 %s（%s）。\n' "$KANSHAN_DEVICE_NAME" "$KANSHAN_RUNTIME_NAME"
    fi
    if [[ "$KANSHAN_DEVICE_STATE" != Booted && "$KANSHAN_DEVICE_STATE" != Booting ]]; then
        if ! xcrun simctl boot "$KANSHAN_DEVICE_ID" > "$KANSHAN_TEMP/boot.log" 2>&1; then
            tail -n 20 "$KANSHAN_TEMP/boot.log" >&2
            fail "无法启动模拟器。"
        fi
    fi
    if ! xcrun simctl bootstatus "$KANSHAN_DEVICE_ID" -b > "$KANSHAN_TEMP/boot.log" 2>&1; then
        tail -n 20 "$KANSHAN_TEMP/boot.log" >&2
        fail "模拟器未完成启动。"
    fi
    KANSHAN_DESTINATION="platform=iOS Simulator,id=$KANSHAN_DEVICE_ID"
fi

mkdir -p "$KANSHAN_DERIVED_DATA"
KANSHAN_BUILD_LOG="$KANSHAN_DERIVED_DATA/kanshan-build.log"
printf '正在构建 Kanshan…\n'
if ! xcodebuild -quiet -project "$KANSHAN_PROJECT" -scheme Kanshan \
    -configuration Debug -sdk iphonesimulator -destination "$KANSHAN_DESTINATION" \
    -derivedDataPath "$KANSHAN_DERIVED_DATA" CODE_SIGNING_ALLOWED=NO build \
    > "$KANSHAN_BUILD_LOG" 2>&1; then
    tail -n 60 "$KANSHAN_BUILD_LOG" >&2
    fail "构建失败。完整日志：$KANSHAN_BUILD_LOG"
fi

KANSHAN_APP="$KANSHAN_DERIVED_DATA/Build/Products/Debug-iphonesimulator/Kanshan.app"
[[ -d "$KANSHAN_APP" ]] || fail "构建结束但没有找到 Kanshan.app。"
printf '构建成功：%s\n' "$KANSHAN_APP"
if [[ "$KANSHAN_BUILD_ONLY" == true ]]; then
    exit 0
fi

if ! xcrun simctl install "$KANSHAN_DEVICE_ID" "$KANSHAN_APP" > "$KANSHAN_TEMP/install.log" 2>&1; then
    tail -n 20 "$KANSHAN_TEMP/install.log" >&2
    fail "无法安装到模拟器。"
fi
open -a "$DEVELOPER_DIR/Applications/Simulator.app" --args -CurrentDeviceUDID "$KANSHAN_DEVICE_ID"
launch_kanshan() {
    if [[ -n "${KANSHAN_API_BASE_URL:-}" ]]; then
        SIMCTL_CHILD_KANSHAN_API_BASE_URL="$KANSHAN_API_BASE_URL" \
            xcrun simctl launch --terminate-running-process "$KANSHAN_DEVICE_ID" "$KANSHAN_BUNDLE_ID"
    else
        xcrun simctl launch --terminate-running-process "$KANSHAN_DEVICE_ID" "$KANSHAN_BUNDLE_ID"
    fi
}
if ! launch_kanshan > "$KANSHAN_TEMP/launch.log" 2>&1; then
    tail -n 20 "$KANSHAN_TEMP/launch.log" >&2
    fail "应用已安装，但启动失败。"
fi
printf '已在模拟器启动看山来信。构建日志：%s\n' "$KANSHAN_BUILD_LOG"
