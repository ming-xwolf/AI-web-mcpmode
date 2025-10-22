#!/bin/bash

# AI-web-mcpmode Backend 停止脚本

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 默认端口
DEFAULT_PORT=8003
PORT=${BACKEND_PORT:-$DEFAULT_PORT}

log_info "🛑 停止 AI-web-mcpmode Backend 服务"
log_info "🔌 检查端口: $PORT"

# 查找占用端口的进程
PIDS=$(lsof -ti:$PORT 2>/dev/null)

if [ -z "$PIDS" ]; then
    log_warning "端口 $PORT 上没有运行的服务"
    exit 0
fi

log_info "找到运行中的进程: $PIDS"

# 终止进程
for PID in $PIDS; do
    log_info "正在终止进程 $PID..."
    if kill -TERM $PID 2>/dev/null; then
        log_success "进程 $PID 已发送终止信号"
    else
        log_warning "无法终止进程 $PID，尝试强制终止..."
        if kill -KILL $PID 2>/dev/null; then
            log_success "进程 $PID 已强制终止"
        else
            log_error "无法终止进程 $PID"
        fi
    fi
done

# 等待进程完全终止
sleep 2

# 再次检查
REMAINING_PIDS=$(lsof -ti:$PORT 2>/dev/null)
if [ -z "$REMAINING_PIDS" ]; then
    log_success "✅ 所有服务已成功停止"
else
    log_error "❌ 仍有进程在运行: $REMAINING_PIDS"
    exit 1
fi
