#!/bin/bash

# AI-web-mcpmode Frontend 停止脚本
# 功能：
# 1) 根据端口查找并终止本地静态服务器（如 python -m http.server）
# 2) 若发现 .config.json.backup，则恢复为 config.json

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

PORT="8080"

usage() {
    cat <<EOF
用法: $(basename "$0") [选项]

选项：
  -p, --port <端口>   指定要停止的前端服务端口（默认 8080）
  -h, --help          显示帮助

示例：
  $(basename "$0") --port 8080
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -p|--port)
            PORT="$2"; shift 2;;
        -h|--help)
            usage; exit 0;;
        *)
            log_error "未知参数: $1"; usage; exit 1;;
    esac
done

log_info "📁 前端目录: $SCRIPT_DIR"
log_info "🔌 目标端口: $PORT"

# 终止监听端口的进程
stop_on_port() {
    local port="$1"
    local pids
    if lsof -Pi :"$port" -sTCP:LISTEN -t >/dev/null 2>&1; then
        pids=$(lsof -Pi :"$port" -sTCP:LISTEN -t | tr '\n' ' ')
        log_info "发现占用端口 $port 的进程: $pids"
        # 优雅结束
        kill $pids 2>/dev/null || true
        sleep 1
        # 若仍存活，强制结束
        if lsof -Pi :"$port" -sTCP:LISTEN -t >/dev/null 2>&1; then
            log_warning "进程未结束，尝试强制终止"
            pids=$(lsof -Pi :"$port" -sTCP:LISTEN -t | tr '\n' ' ')
            kill -9 $pids 2>/dev/null || true
            sleep 1
        fi
        if lsof -Pi :"$port" -sTCP:LISTEN -t >/dev/null 2>&1; then
            log_error "仍有进程占用端口 $port，请手动处理"
            exit 1
        fi
        log_success "端口 $port 已空闲"
    else
        log_info "端口 $port 未被占用，无需停止"
    fi
}

# 恢复配置（若存在备份）
restore_config_if_needed() {
    local backup_file=".config.json.backup"
    local target_file="config.json"
    if [[ -f "$backup_file" ]]; then
        log_info "检测到备份文件，正在恢复 $target_file"
        mv -f "$backup_file" "$target_file"
        log_success "已恢复 $target_file"
    else
        log_info "未发现备份文件，无需恢复"
    fi
}

main() {
    log_info "=========================================="
    log_info "🧬 AI-web-mcpmode Frontend 停止脚本"
    log_info "=========================================="

    stop_on_port "$PORT"
    restore_config_if_needed

    log_success "已完成停止操作"
}

main "$@"


