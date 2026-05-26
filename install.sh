#!/usr/bin/env bash
set -euo pipefail

GITHUB_REPO="${GITHUB_REPO:-YOUR_GITHUB_USERNAME/V2bX}"
SERVICE_NAME="V2bX"
INSTALL_DIR="/usr/local/V2bX"
CONFIG_DIR="/etc/V2bX"
CONFIG_FILE="${CONFIG_DIR}/config.json"
BIN_PATH="${INSTALL_DIR}/V2bX"
LINK_PATH="/usr/bin/V2bX"
TMP_DIR="/tmp/v2bx-install"

red() { printf '\033[31m%s\033[0m\n' "$*"; }
green() { printf '\033[32m%s\033[0m\n' "$*"; }
yellow() { printf '\033[33m%s\033[0m\n' "$*"; }

need_root() {
  if [ "$(id -u)" -ne 0 ]; then
    red "请使用 root 权限运行：sudo bash install.sh"
    exit 1
  fi
}

need_repo() {
  if [ "$GITHUB_REPO" = "YOUR_GITHUB_USERNAME/V2bX" ]; then
    red "请先把 install.sh 里的 GITHUB_REPO 改成你的 GitHub 仓库，例如：yourname/V2bX"
    red "也可以临时这样运行：GITHUB_REPO=yourname/V2bX bash install.sh"
    exit 1
  fi
}

download() {
  local url="$1"
  local output="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 --connect-timeout 15 -o "$output" "$url"
    return
  fi
  if command -v wget >/dev/null 2>&1; then
    wget -O "$output" "$url"
    return
  fi
  red "未找到 curl 或 wget"
  exit 1
}

detect_asset_name() {
  local os arch arm
  os="$(uname -s | tr '[:upper:]' '[:lower:]')"
  arch="$(uname -m)"
  case "$os" in
    linux) ;;
    *) red "当前脚本只支持 Linux"; exit 1 ;;
  esac

  case "$arch" in
    x86_64|amd64) echo "linux-64" ;;
    i386|i686) echo "linux-32" ;;
    aarch64|arm64) echo "linux-arm64-v8a" ;;
    armv5*) echo "linux-arm32-v5" ;;
    armv6*) echo "linux-arm32-v6" ;;
    armv7*) echo "linux-arm32-v7a" ;;
    riscv64) echo "linux-riscv64" ;;
    s390x) echo "linux-s390x" ;;
    ppc64le) echo "linux-ppc64le" ;;
    ppc64) echo "linux-ppc64" ;;
    mips64le) echo "linux-mips64le" ;;
    mips64) echo "linux-mips64" ;;
    mipsle) echo "linux-mips32le" ;;
    mips) echo "linux-mips32" ;;
    *)
      red "不支持的架构：$arch"
      exit 1
      ;;
  esac
}

latest_version() {
  local api_file tag
  api_file="${TMP_DIR}/latest.json"
  download "https://api.github.com/repos/${GITHUB_REPO}/releases/latest" "$api_file"
  tag="$(sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$api_file" | head -n 1)"
  if [ -z "$tag" ]; then
    red "无法获取最新 Release，请确认仓库 ${GITHUB_REPO} 已发布 Release"
    exit 1
  fi
  echo "$tag"
}

install_systemd_service() {
  cat >/etc/systemd/system/${SERVICE_NAME}.service <<EOF
[Unit]
Description=V2bX Service
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=root
WorkingDirectory=${INSTALL_DIR}
ExecStart=${BIN_PATH} server -c ${CONFIG_FILE}
Restart=on-failure
RestartSec=5s
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
EOF
  systemctl daemon-reload
  systemctl enable ${SERVICE_NAME}
}

main() {
  need_root
  need_repo

  local version asset_name asset_file asset_url zip_file
  version="${1:-${VERSION:-}}"
  rm -rf "$TMP_DIR"
  mkdir -p "$TMP_DIR"

  if [ -z "$version" ]; then
    version="$(latest_version)"
  fi

  asset_name="$(detect_asset_name)"
  asset_file="V2bX-${asset_name}.zip"
  asset_url="https://github.com/${GITHUB_REPO}/releases/download/${version}/${asset_file}"
  zip_file="${TMP_DIR}/${asset_file}"

  yellow "下载 ${asset_url}"
  download "$asset_url" "$zip_file"

  if ! command -v unzip >/dev/null 2>&1; then
    red "未找到 unzip，请先安装 unzip 后重试"
    exit 1
  fi

  systemctl stop ${SERVICE_NAME} >/dev/null 2>&1 || true

  mkdir -p "$INSTALL_DIR" "$CONFIG_DIR"
  unzip -o "$zip_file" -d "$INSTALL_DIR" >/dev/null
  chmod +x "$BIN_PATH"
  ln -sf "$BIN_PATH" "$LINK_PATH"

  if [ ! -f "$CONFIG_FILE" ]; then
    if [ -f "${INSTALL_DIR}/config.json" ]; then
      cp "${INSTALL_DIR}/config.json" "$CONFIG_FILE"
      yellow "已生成默认配置：${CONFIG_FILE}，请修改后再启动"
    else
      red "未找到默认 config.json，请手动创建 ${CONFIG_FILE}"
    fi
  fi

  install_systemd_service

  if [ -f "$CONFIG_FILE" ]; then
    systemctl restart ${SERVICE_NAME}
    green "V2bX 已安装/更新到 ${version}"
    green "查看状态：systemctl status ${SERVICE_NAME}"
  else
    green "V2bX 已安装到 ${INSTALL_DIR}"
    yellow "请创建 ${CONFIG_FILE} 后执行：systemctl restart ${SERVICE_NAME}"
  fi
}

main "$@"
