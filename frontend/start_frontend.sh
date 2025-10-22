#!/bin/bash

# AI-web-mcpmode Frontend 启动脚本
# 功能：
# 1) 以本地静态服务器方式启动前端
# 2) 支持在本地直连后端/经代理相对路径两种配置间切换（临时覆盖 config.json，退出时恢复）
# 3) 端口、主机可配，健康检查，自动打开浏览器

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 默认参数
HOST="127.0.0.1"
PORT="8080"
MODE="local"         # local | proxy
AUTO_OPEN=true        # 自动打开浏览器

CONFIG_FILE="config.json"
DOCKER_CONFIG_FILE="config.docker.json"
BACKUP_FILE=".config.json.backup"

usage() {
    cat <<EOF
用法: $(basename "$0") [选项]

选项：
  -p, --port <端口>          指定前端服务器端口（默认 8080）
  -H, --host <主机>          指定监听主机（默认 127.0.0.1）
  -m, --mode <模式>          配置模式：local 或 proxy（默认 local）
                             - local：使用当前 \`config.json\`（直连后端，如 http://localhost:8003）
                             - proxy：使用 \`config.docker.json\`（走相对路径 /api /ws/chat）
  --no-open                  不自动打开浏览器
  -h, --help                 显示帮助

示例：
  $(basename "$0") --port 8080 --mode local
  $(basename "$0") -p 8080 -m proxy
EOF
}

# 参数解析
while [[ $# -gt 0 ]]; do
    case "$1" in
        -p|--port)
            PORT="$2"; shift 2;;
        -H|--host)
            HOST="$2"; shift 2;;
        -m|--mode)
            MODE="$2"; shift 2;;
        --no-open)
            AUTO_OPEN=false; shift;;
        -h|--help)
            usage; exit 0;;
        *)
            log_error "未知参数: $1"; usage; exit 1;;
    esac
done

if [[ "$MODE" != "local" && "$MODE" != "proxy" ]]; then
    log_error "模式必须是 local 或 proxy"
    exit 1
fi

log_info "📁 前端目录: $SCRIPT_DIR"
log_info "🌐 监听: http://$HOST:$PORT"
log_info "🧩 配置模式: $MODE"

# 基础检查
if [[ ! -f "index.html" ]]; then
    log_error "未找到 index.html，请在前端根目录运行脚本"
    exit 1
fi

if [[ ! -f "$CONFIG_FILE" ]]; then
    log_error "未找到 $CONFIG_FILE，请确认前端配置是否完整"
    exit 1
fi

if [[ "$MODE" == "proxy" && ! -f "$DOCKER_CONFIG_FILE" ]]; then
    log_error "模式为 proxy，但未找到 $DOCKER_CONFIG_FILE"
    exit 1
fi

# 端口占用处理
free_port() {
    local port="$1"
    if lsof -Pi :"$port" -sTCP:LISTEN -t >/dev/null 2>&1; then
        log_warning "端口 $port 已被占用"
        local pid
        pid=$(lsof -Pi :"$port" -sTCP:LISTEN -t || true)
        if [[ -n "$pid" ]]; then
            log_info "尝试终止进程: $pid"
            kill -9 "$pid" 2>/dev/null || true
            sleep 1
        fi
        if lsof -Pi :"$port" -sTCP:LISTEN -t >/dev/null 2>&1; then
            log_error "无法释放端口 $port，请手动处理"
            exit 1
        fi
    fi
}

# 配置切换：启动时临时覆盖，退出时恢复
restore_config() {
    if [[ -f "$BACKUP_FILE" ]]; then
        mv -f "$BACKUP_FILE" "$CONFIG_FILE" || true
        log_info "已恢复 $CONFIG_FILE"
    fi
}

prepare_config() {
    # 备份当前 config.json
    if [[ -f "$CONFIG_FILE" ]]; then
        cp -f "$CONFIG_FILE" "$BACKUP_FILE"
    fi
    if [[ "$MODE" == "proxy" ]]; then
        log_info "使用 $DOCKER_CONFIG_FILE 临时覆盖 $CONFIG_FILE（相对路径 /api /ws/chat）"
        cp -f "$DOCKER_CONFIG_FILE" "$CONFIG_FILE"
    else
        log_info "保持本地直连配置（使用现有 $CONFIG_FILE）"
    fi
}

# 健康检查：等待静态站点可访问
health_check() {
    local max_retries=20
    local delay=0.3
    local url="http://$HOST:$PORT/config.json"
    for ((i=1; i<=max_retries; i++)); do
        if curl -fsS "$url" >/dev/null 2>&1; then
            log_success "前端就绪: $url"
            return 0
        fi
        sleep "$delay"
    done
    log_warning "健康检查未通过，但服务器可能已启动。您可手动访问: http://$HOST:$PORT"
}

# 选择可用的简单HTTP服务器
start_server() {
    if command -v python3 >/dev/null 2>&1; then
        log_info "使用 python3 -m http.server 启动静态服务"
        # 使用 --bind 指定 host，兼容 macOS/Linux
        python3 -m http.server "$PORT" --bind "$HOST" 2>&1 &
        echo $!
    elif command -v python >/dev/null 2>&1; then
        log_info "使用 python -m http.server 启动静态服务"
        python -m http.server "$PORT" --bind "$HOST" 2>&1 &
        echo $!
    else
        log_error "未找到 Python，请安装 Python 3 或改用其它静态服务器"
        exit 1
    fi
}

open_browser() {
    local url="http://$HOST:$PORT/index.html"
    if [[ "$AUTO_OPEN" == true ]]; then
        if command -v open >/dev/null 2>&1; then
            open "$url" || true
        elif command -v xdg-open >/dev/null 2>&1; then
            xdg-open "$url" || true
        else
            log_warning "未找到系统打开命令，请手动访问: $url"
        fi
    else
        log_info "已禁用自动打开浏览器。访问: $url"
    fi
}

main() {
    log_info "=========================================="
    log_info "🧬 AI-web-mcpmode Frontend 启动脚本"
    log_info "=========================================="

    free_port "$PORT"

    prepare_config
    trap 'log_info "🛑 收到停止信号，正在清理..."; restore_config; exit 0' INT TERM

    local server_pid
    server_pid=$(start_server)
    log_success "静态服务器已启动，PID: $server_pid"

    # 小等待，避免健康检查过早
    sleep 0.5
    health_check || true
    open_browser

    log_info "按 Ctrl+C 停止服务..."
    wait "$server_pid" || true
}

main "$@"


