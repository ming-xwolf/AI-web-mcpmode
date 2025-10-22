#!/bin/bash

# AI-web-mcpmode Backend 启动脚本
# 支持conda环境自动激活和依赖检查

set -e  # 遇到错误立即退出

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 日志函数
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

# 获取脚本所在目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
PROJECT_NAME=$(basename "$PROJECT_ROOT")

log_info "🚀 启动 AI-web-mcpmode Backend"
log_info "📁 项目目录: $PROJECT_ROOT"
log_info "📁 脚本目录: $SCRIPT_DIR"

# 加载 .env（若存在）
load_env() {
    cd "$SCRIPT_DIR"
    if [ -f ".env" ]; then
        log_info "🔄 加载 .env 环境变量（仅解析 KEY=VALUE 行）"
        while IFS= read -r raw_line || [ -n "$raw_line" ]; do
            # 去除开头结尾空白并移除行内注释
            line="${raw_line%%#*}"
            line="${line%$'\r'}"        # 处理CRLF
            line="${line%%[[:space:]]*}" # 若整行是注释或只有空白则忽略
            # 跳过空行
            if [ -z "$line" ]; then
                continue
            fi
            # 仅处理形如 KEY=VALUE 的行
            case "$line" in
                [A-Za-z_][A-Za-z0-9_]*=*)
                    key="${line%%=*}"
                    val="${line#*=}"
                    # 去除包裹引号
                    if [ "${val#\"}" != "$val" ] && [ "${val%\"}" != "$val" ]; then
                        val="${val#\"}"; val="${val%\"}"
                    elif [ "${val#\'}" != "$val" ] && [ "${val%\'}" != "$val" ]; then
                        val="${val#\'}"; val="${val%\'}"
                    fi
                    export "$key=$val"
                    ;;
                *)
                    # 非 KEY=VALUE 行忽略，避免执行任意内容
                    :
                    ;;
            esac
        done < .env
    fi
}

# 检查Python环境
check_python() {
    log_info "🐍 检查Python环境..."
    
    if command -v python3 &> /dev/null; then
        PYTHON_CMD="python3"
    elif command -v python &> /dev/null; then
        PYTHON_CMD="python"
    else
        log_error "未找到Python环境，请先安装Python 3.8+"
        exit 1
    fi
    
    PYTHON_VERSION=$($PYTHON_CMD --version 2>&1 | cut -d' ' -f2)
    log_success "Python版本: $PYTHON_VERSION"
}

# 检查conda环境
check_conda() {
    log_info "🔍 检查conda环境..."
    
    if command -v conda &> /dev/null; then
        log_success "找到conda环境"
        
        # 检查是否存在web-mcp-backend conda环境
        if conda env list | grep -q "^web-mcp-backend "; then
            log_info "激活conda环境: web-mcp-backend"
            eval "$(conda shell.bash hook)"
            conda activate web-mcp-backend
            log_success "已激活conda环境: web-mcp-backend"
        else
            log_warning "未找到conda环境: web-mcp-backend"
            log_info "使用系统Python环境"
        fi
    else
        log_warning "未找到conda，使用系统Python环境"
    fi
}

# 检查依赖
check_dependencies() {
    log_info "📦 检查依赖..."
    
    cd "$SCRIPT_DIR"
    
    if [ ! -f "requirements.txt" ]; then
        log_error "未找到requirements.txt文件"
        exit 1
    fi
    
    # 检查关键依赖
    local missing_deps=()
    
    if ! $PYTHON_CMD -c "import fastapi" 2>/dev/null; then
        missing_deps+=("fastapi")
    fi
    
    if ! $PYTHON_CMD -c "import uvicorn" 2>/dev/null; then
        missing_deps+=("uvicorn")
    fi
    
    if ! $PYTHON_CMD -c "import langchain_mcp_adapters" 2>/dev/null; then
        missing_deps+=("langchain-mcp-adapters")
    fi
    
    if [ ${#missing_deps[@]} -gt 0 ]; then
        log_warning "缺少依赖: ${missing_deps[*]}"
        log_info "正在安装依赖..."
        pip install -r requirements.txt
        log_success "依赖安装完成"
    else
        log_success "所有依赖已安装"
    fi
}

# 检查环境变量
check_env() {
    log_info "🔧 检查环境变量..."
    
    local missing_vars=()
    
    if [ -z "$OPENAI_API_KEY" ]; then
        missing_vars+=("OPENAI_API_KEY")
    fi
    
    if [ -z "$OPENAI_BASE_URL" ]; then
        log_warning "OPENAI_BASE_URL 未设置，将使用默认值"
    fi
    
    if [ ${#missing_vars[@]} -gt 0 ]; then
        log_error "缺少必需的环境变量: ${missing_vars[*]}"
        log_info "请设置以下环境变量："
        for var in "${missing_vars[@]}"; do
            echo "  export $var=your_value_here"
        done
        log_info "或者创建 .env 文件"
        exit 1
    fi
    
    log_success "环境变量检查通过"
}

# 检查配置文件
check_config() {
    log_info "⚙️ 检查配置文件..."
    
    if [ ! -f "mcp.json" ]; then
        log_error "未找到mcp.json配置文件"
        exit 1
    fi
    
    # 验证JSON格式
    if ! $PYTHON_CMD -c "import json; json.load(open('mcp.json'))" 2>/dev/null; then
        log_error "mcp.json配置文件格式错误"
        exit 1
    fi
    
    log_success "配置文件检查通过"
}

# 检查端口
check_port() {
    local port=${BACKEND_PORT:-8003}
    log_info "🔌 检查端口 $port..."
    
    if lsof -Pi :$port -sTCP:LISTEN -t >/dev/null 2>&1; then
        log_warning "端口 $port 已被占用"
        log_info "正在尝试终止占用进程..."
        
        local pid=$(lsof -Pi :$port -sTCP:LISTEN -t)
        if [ ! -z "$pid" ]; then
            kill -9 $pid 2>/dev/null || true
            sleep 2
        fi
        
        # 再次检查
        if lsof -Pi :$port -sTCP:LISTEN -t >/dev/null 2>&1; then
            log_error "无法释放端口 $port，请手动处理"
            exit 1
        fi
    fi
    
    log_success "端口 $port 可用"
}

# 启动服务
start_service() {
    log_info "🚀 启动Backend服务..."
    
    cd "$SCRIPT_DIR"

    # 设置默认环境变量
    export BACKEND_PORT=${BACKEND_PORT:-8003}
    export OPENAI_TEMPERATURE=${OPENAI_TEMPERATURE:-0.2}
    export OPENAI_TIMEOUT=${OPENAI_TIMEOUT:-60}
    
    log_info "配置信息："
    log_info "  端口: $BACKEND_PORT"
    log_info "  温度: $OPENAI_TEMPERATURE"
    log_info "  超时: $OPENAI_TIMEOUT"
    
    # 启动uvicorn
    log_success "正在启动服务..."
    exec uvicorn main:app \
        --host 0.0.0.0 \
        --port $BACKEND_PORT \
        --reload \
        --log-level info
}

# 主函数
main() {
    log_info "=========================================="
    log_info "🤖 AI-web-mcpmode Backend 启动脚本"
    log_info "=========================================="
    
    check_python
    check_conda
    load_env
    check_dependencies
    check_env
    check_config
    check_port
    start_service
}

# 信号处理
trap 'log_info "🛑 收到停止信号，正在关闭服务..."; exit 0' INT TERM

# 运行主函数
main "$@"
