#!/usr/bin/env bash
# 下载 Hyperledger Fabric 二进制工具（peer、orderer、cryptogen 等）到 blockchain/bin/
#
# 用法:
#   bash blockchain/install-binaries.sh
#
# 环境变量:
#   FABRIC_VERSION  Fabric 版本，默认 3.1.1
#
# 说明: 官方 install-fabric.sh 不支持自定义安装目录，会把二进制解压到当前
#       工作目录，因此本脚本先在临时目录中安装，再将 bin 内容拷贝到
#       blockchain/bin/，最后清理临时目录。
set -euo pipefail

FABRIC_VERSION="${FABRIC_VERSION:-3.1.1}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
INSTALL_DIR="${SCRIPT_DIR}/bin"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

mkdir -p "$INSTALL_DIR"

echo "===> 下载官方 install-fabric.sh (Fabric ${FABRIC_VERSION})"
curl -fsSL https://raw.githubusercontent.com/hyperledger/fabric/main/scripts/install-fabric.sh \
    -o "${TMP_DIR}/install-fabric.sh"

echo "===> 在临时目录安装 Fabric 二进制"
(cd "$TMP_DIR" && bash install-fabric.sh --fabric-version "$FABRIC_VERSION" binary)

echo "===> 拷贝二进制到 ${INSTALL_DIR}"
cp -R "${TMP_DIR}/bin/." "$INSTALL_DIR/"
chmod +x "$INSTALL_DIR"/*

echo "===> 完成，Fabric 二进制已安装到 ${INSTALL_DIR}"
