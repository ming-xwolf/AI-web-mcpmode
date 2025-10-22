# Streamable HTTP 支持说明

## 概述

AI-web-mcpmode backend模块现已支持streamable-http传输协议，这是对传统SSE（Server-Sent Events）的改进，提供更高效的流式通信方式。

## 更新内容

### 1. 依赖更新
- `langchain-mcp-adapters`: 0.1.0 → >=0.1.9
- 支持streamable-http传输协议

### 2. 配置文件更新
在 `mcp.json` 中添加了streamable-http服务器配置：

```json
{
  "servers": {
    "finance-data-server": {
      "url": "http://106.14.205.176:3101/sse",
      "transport": "sse"
    },
    "finance-data-server-streamable": {
      "url": "http://106.14.205.176:3101/mcp",
      "transport": "streamable_http"
    }
  }
}
```

### 3. 代码更新
- 更新了MCP客户端配置以支持streamable-http
- 添加了streamable-http特定的配置选项
- 保持了向后兼容性，SSE传输仍然可用

## 安装和更新

### 自动更新（推荐）
```bash
cd AI-web-mcpmode/backend
./update_dependencies.sh
```

### 手动更新
```bash
# 激活conda环境（如果使用）
conda activate your-project-name

# 更新依赖
pip install --upgrade langchain-mcp-adapters>=0.1.9
pip install -r requirements.txt
```

## 使用方法

### 1. 配置MCP服务器
确保您的MCP服务器支持streamable-http协议，并在配置文件中添加相应的服务器配置。

### 2. 选择传输协议
- **SSE**: 传统方式，兼容性好
- **streamable-http**: 新方式，性能更好

### 3. 服务器配置示例
```json
{
  "servers": {
    "my-server-sse": {
      "url": "http://localhost:3000/sse",
      "transport": "sse"
    },
    "my-server-streamable": {
      "url": "http://localhost:3000/mcp",
      "transport": "streamable_http"
    }
  }
}
```

## 技术细节

### Streamable HTTP vs SSE
- **SSE**: 单向流式传输，基于HTTP/1.1
- **Streamable HTTP**: 双向流式传输，支持更复杂的交互模式

### 配置选项
```python
# streamable-http特定配置
server_cfg['streaming'] = True
server_cfg['streaming_mode'] = 'streamable_http'
```

## 故障排除

### 1. 连接失败
- 检查MCP服务器是否支持streamable-http
- 验证URL和端口是否正确
- 查看服务器日志

### 2. 版本兼容性
- 确保langchain-mcp-adapters版本 >= 0.1.9
- 检查其他依赖的兼容性

### 3. 回退到SSE
如果streamable-http有问题，可以临时使用SSE传输：
```json
{
  "transport": "sse"
}
```

## 性能优势

使用streamable-http相比SSE的优势：
- 更低的延迟
- 更高的吞吐量
- 更好的错误处理
- 支持更复杂的流式交互

## 注意事项

1. 确保MCP服务器支持streamable-http协议
2. 某些代理服务器可能不支持streamable-http
3. 建议在生产环境中进行充分测试
4. 保持SSE作为备用方案

## 相关链接

- [langchain-mcp-adapters文档](https://github.com/langchain-ai/langchain-mcp-adapters)
- [MCP协议规范](https://modelcontextprotocol.io/)
- [Streamable HTTP规范](https://modelcontextprotocol.io/specification/transports/streamable-http)
