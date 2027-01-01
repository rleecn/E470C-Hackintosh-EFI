#!/usr/bin/env bash
# 生成指定机型的 SMBIOS 三码（Serial/MLB/UUID/ROM）并写入 OpenCore 配置，
# 同时同步 USBMap.kext 的 model，避免机型与 USB 端口映射不一致。
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
CONFIG_PLIST="$REPO_DIR/EFI/OC/config.plist"
USB_MAP_PLIST="$REPO_DIR/EFI/OC/Kexts/USBMap.kext/Contents/Info.plist"
MODEL="MacBookPro14,1"
OPENCORE_VERSION="${OPENCORE_VERSION:-1.0.9}"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/gen-smbios"

usage() {
  cat <<EOF
用法: $(basename "$0") [-m 机型]

生成 MacBookPro14,1（默认）的三码并写入仓库 EFI/OC/config.plist，
同时把 USBMap.kext 的 model 同步为同一机型。

选项:
  -m MODEL    指定 SMBIOS 机型，默认 MacBookPro14,1
  -h          显示帮助

环境变量:
  MACSERIAL    指定本地 macserial 可执行文件路径
  OPENCORE_VERSION  下载 macserial 时使用的 OpenCorePkg 版本，默认 1.0.9

注意: 每次运行都会生成新的随机三码；写入后需把 EFI 同步到启动盘并 Reset NVRAM 才生效。
EOF
}

while getopts ":m:h" opt; do
  case "$opt" in
    m) MODEL="$OPTARG" ;;
    h) usage; exit 0 ;;
    \?) echo "未知参数: -$OPTARG" >&2; usage >&2; exit 2 ;;
    :) echo "参数 -$OPTARG 缺少值" >&2; usage >&2; exit 2 ;;
  esac
done
shift $((OPTIND - 1))
if [ "$#" -gt 0 ]; then
  echo "多余参数: $*" >&2
  usage >&2
  exit 2
fi

[ -f "$CONFIG_PLIST" ] || { echo "找不到 $CONFIG_PLIST，请在仓库内运行本脚本" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "需要 python3 才能修改 plist" >&2; exit 1; }

find_macserial() {
  if [ -n "${MACSERIAL:-}" ]; then
    [ -x "$MACSERIAL" ] && { printf '%s\n' "$MACSERIAL"; return; }
    echo "MACSERIAL 指定的文件不可执行: $MACSERIAL" >&2
    exit 1
  fi
  if command -v macserial >/dev/null 2>&1; then
    command -v macserial
    return
  fi
  if [ -x "$CACHE_DIR/macserial" ]; then
    printf '%s\n' "$CACHE_DIR/macserial"
    return
  fi
}

# 本地没有 macserial 时，从 OpenCorePkg 发布包中只提取 macserial 并缓存。
fetch_macserial() {
  mkdir -p "$CACHE_DIR"
  echo "未找到 macserial，正在从 OpenCorePkg ${OPENCORE_VERSION} 中提取..."
  python3 - "$OPENCORE_VERSION" "$CACHE_DIR/macserial" <<'PY'
import json
import os
import re
import struct
import subprocess
import sys
import zlib

version, output = sys.argv[1], sys.argv[2]


def run(args, timeout=180, retries=3):
    last = None
    for _ in range(retries):
        try:
            return subprocess.run(args, check=True, capture_output=True, timeout=timeout)
        except subprocess.CalledProcessError as exc:
            last = f"curl 退出码 {exc.returncode}"
        except subprocess.TimeoutExpired:
            last = "curl 请求超时"
        except OSError as exc:
            last = str(exc)
            break
    raise RuntimeError(last or "curl 请求失败")


def main():
    rel = json.loads(run([
        "curl", "-sL", "--max-time", "40",
        f"https://api.github.com/repos/acidanthera/OpenCorePkg/releases/tags/{version}",
    ], timeout=50).stdout)
    assets = [a for a in rel.get("assets", []) if re.fullmatch(r"OpenCore-.*-RELEASE\.zip", a.get("name", ""))]
    if not assets:
        raise RuntimeError(f"OpenCorePkg {version} 发布包中未找到 RELEASE zip")
    asset = assets[0]
    size = asset["size"]

    head = run(["curl", "-sI", "--max-time", "40", "-H", "Accept: application/octet-stream", asset["url"]], timeout=50).stdout.decode(errors="replace")
    loc = next((line.split(":", 1)[1].strip() for line in head.splitlines() if line.lower().startswith("location:")), None)
    if not loc:
        raise RuntimeError("无法获取发布包下载地址")

    def fetch_range(start, end):
        return run(["curl", "-sL", "--max-time", "170", "-r", f"{start}-{end}", loc], timeout=180).stdout

    tail_len = 65536
    tail = fetch_range(size - tail_len, size - 1)
    eocd = tail.rfind(b"PK\x05\x06")
    if eocd < 0:
        raise RuntimeError("无法解析 zip 目录")
    cd_size, cd_off = struct.unpack_from("<II", tail, eocd + 12)
    cd_start_in_tail = len(tail) - (size - cd_off)
    if cd_start_in_tail >= 0:
        cd = tail[cd_start_in_tail:cd_start_in_tail + cd_size]
    else:
        cd = fetch_range(cd_off, cd_off + cd_size - 1)

    target = None
    pos = 0
    while pos < len(cd) and cd[pos:pos + 4] == b"PK\x01\x02":
        method, = struct.unpack_from("<H", cd, pos + 10)
        comp_size, uncomp_size = struct.unpack_from("<II", cd, pos + 20)
        name_len, extra_len, comment_len = struct.unpack_from("<HHH", cd, pos + 28)
        local_off, = struct.unpack_from("<I", cd, pos + 42)
        name = cd[pos + 46:pos + 46 + name_len].decode(errors="replace")
        if name == "Utilities/macserial/macserial":
            target = (method, comp_size, uncomp_size, local_off)
            break
        pos += 46 + name_len + extra_len + comment_len
    if not target:
        raise RuntimeError("发布包中未找到 Utilities/macserial/macserial")

    method, comp_size, uncomp_size, local_off = target
    header = fetch_range(local_off, local_off + 29)
    _, _, _, _, _, _, _, _, _, name_len, extra_len = struct.unpack("<IHHHHHIIIHH", header)
    data = fetch_range(local_off + 30 + name_len + extra_len,
                       local_off + 30 + name_len + extra_len + comp_size - 1)
    if method == 8:
        payload = zlib.decompress(data, -15)
    elif method == 0:
        payload = data
    else:
        raise RuntimeError(f"不支持的 zip 压缩方式: {method}")
    if len(payload) != uncomp_size:
        raise RuntimeError("macserial 解压大小不匹配")
    with open(output, "wb") as f:
        f.write(payload)
    os.chmod(output, 0o755)


try:
    main()
except Exception as exc:
    print(f"提取 macserial 失败: {exc}", file=sys.stderr)
    sys.exit(1)
PY
}

MACSERIAL_PATH="$(find_macserial || true)"
if [ -z "$MACSERIAL_PATH" ]; then
  fetch_macserial
  MACSERIAL_PATH="$CACHE_DIR/macserial"
fi

[ -x "$MACSERIAL_PATH" ] || { echo "macserial 不可执行: $MACSERIAL_PATH" >&2; exit 1; }

PAIR="$("$MACSERIAL_PATH" -m "$MODEL" -n 1 | head -n 1)"
SERIAL="$(printf '%s' "$PAIR" | awk -F'|' '{gsub(/[[:space:]]/, "", $1); print $1}')"
MLB="$(printf '%s' "$PAIR" | awk -F'|' '{gsub(/[[:space:]]/, "", $2); print $2}')"
if [ -z "$SERIAL" ] || [ -z "$MLB" ]; then
  echo "macserial 生成失败，机型可能不受支持: $MODEL" >&2
  exit 1
fi

if ! "$MACSERIAL_PATH" -i "$SERIAL" 2>/dev/null | grep -q "Model: .*${MODEL}"; then
  echo "校验失败: 序列号 $SERIAL 与机型 $MODEL 不匹配" >&2
  exit 1
fi
if ! "$MACSERIAL_PATH" --verify "$MLB" 2>/dev/null | grep -q "Valid MLB checksum"; then
  echo "校验失败: MLB $MLB 校验和不正确" >&2
  exit 1
fi

MODEL="$MODEL" SERIAL="$SERIAL" MLB="$MLB" \
python3 - "$CONFIG_PLIST" "$USB_MAP_PLIST" <<'PY'
import os
import plistlib
import secrets
import sys
import uuid

config_path, usb_map_path = sys.argv[1], sys.argv[2]
model = os.environ["MODEL"]
serial = os.environ["SERIAL"]
mlb = os.environ["MLB"]
new_uuid = str(uuid.uuid4()).upper()
new_rom = secrets.token_bytes(6)


def save_atomic(path, data):
    tmp = path + ".tmp"
    with open(tmp, "wb") as f:
        plistlib.dump(data, f, sort_keys=False)
    os.replace(tmp, path)


with open(config_path, "rb") as f:
    config = plistlib.load(f)
generic = config["PlatformInfo"]["Generic"]
generic["SystemProductName"] = model
generic["SystemSerialNumber"] = serial
generic["MLB"] = mlb
generic["SystemUUID"] = new_uuid
generic["ROM"] = new_rom
save_atomic(config_path, config)

print(f"  SystemProductName: {model}")
print(f"  SystemSerialNumber: {serial}")
print(f"  MLB: {mlb}")
print(f"  SystemUUID: {new_uuid}")
print(f"  ROM: {new_rom.hex()}")
print(f"  已写入: {config_path}")

if os.path.isfile(usb_map_path):
    with open(usb_map_path, "rb") as f:
        usb_map = plistlib.load(f)
    for personality in usb_map.get("IOKitPersonalities", {}).values():
        personality["model"] = model
    save_atomic(usb_map_path, usb_map)
    print(f"  已同步 USBMap model: {usb_map_path}")
else:
    print(f"  提示: 未找到 {usb_map_path}，跳过 USB 映射机型同步")
PY

echo
echo "完成。请将更新后的 EFI/OC/config.plist 与 EFI/OC/Kexts/USBMap.kext 同步到启动盘/ESP，"
echo "启动时执行一次 Reset NVRAM 使新三码生效。"
