# claude-mcp-manager

Manage multiple Claude Code MCP servers from one config file. Rotate API keys by updating `.env` and re-running one script.

`claude-mcp-manager` 是一个轻量级 Bash 工具，用来批量注册和重建 Claude Code 的 HTTP MCP 配置。它解决的核心问题很直接：

- 不想手动一条条执行 `claude mcp add`
- API key 过期后，不想回头翻历史命令逐个替换
- 想把 MCP 配置做成可重复构建、可分享、可维护的仓库

## 运行前提

- macOS / Linux
- 已安装并可使用 `claude` 命令
- 已经知道自己的 HTTP MCP endpoint 和对应 token

## 它能做什么

- 从一个 `servers.conf` 批量注册多个 HTTP MCP
- 从 `.env` 或 `.env.<profile>` 读取 token
- 先删后加，快速重建旧配置
- 支持 `--dry-run`，先看命令再执行
- 支持多环境切换，比如 `prod`、`backup`、`test`

## 适合谁

- 正在用 Claude Code 管多个 MCP server 的开发者
- 想把 secret 从 shell history 挪走的人
- 想把个人 MCP 配置整理成一份开源模板的人

## 快速开始

### 1. 克隆仓库

```bash
git clone https://github.com/endlessroadddd/claude-mcp-manager.git
cd claude-mcp-manager
```

### 2. 准备环境变量

```bash
cp .env.example .env
```

编辑 `.env`，填入你自己的 key：

```bash
BIGMODEL_API_KEY=your_bigmodel_api_key
TAVILY_API_KEY=your_tavily_api_key
FIRECRAWL_API_KEY=your_firecrawl_api_key
```

### 3. 编辑 MCP 列表

默认配置文件是 `servers.conf`。

格式如下：

```text
name|url|secret_env_var|header_name|header_prefix|scope
```

示例：

```text
zread|https://open.bigmodel.cn/api/mcp/zread/mcp|BIGMODEL_API_KEY|Authorization|Bearer|user
public-docs|https://example.com/mcp/public||||project
custom-key|https://example.com/mcp/custom|CUSTOM_API_KEY|X-API-Key||user
```

字段说明：

- `name`：Claude Code 里显示的 MCP 名称
- `url`：HTTP MCP 地址
- `secret_env_var`：保存 token 的环境变量名，可留空
- `header_name`：认证 header 名，可留空，默认是 `Authorization`
- `header_prefix`：header 前缀，可留空，默认是 `Bearer`
- `scope`：Claude Code 的 MCP scope，可留空，默认跟脚本的 `--scope` 走

如果你需要 `X-API-Key: <token>` 这种原始 header 值，保留 `header_prefix` 为空即可。

### 4. 执行注册

```bash
chmod +x register-mcps.sh
./register-mcps.sh
```

执行完成后，你可以检查：

```bash
claude mcp list
```

## 常见用法

### 默认环境

```bash
./register-mcps.sh
```

默认会读取：

- `.env`
- `servers.conf`

### 多环境切换

比如你有这些文件：

```text
.env.prod
.env.backup
.env.test
```

就可以这样执行：

```bash
./register-mcps.sh --env prod
./register-mcps.sh --env backup
./register-mcps.sh --env test
```

### 指定 env 文件

```bash
./register-mcps.sh --env-file /path/to/.env.work
```

### 指定配置文件

```bash
./register-mcps.sh --config /path/to/servers.conf
```

### 先预览，不真正执行

```bash
./register-mcps.sh --dry-run
```

## 这个仓库的价值

以前你可能是这样维护 MCP：

```bash
claude mcp add -s user -t http zread https://open.bigmodel.cn/api/mcp/zread/mcp --header "Authorization: Bearer your_api_key"
```

问题在于：

- key 会散落在历史命令里
- 换 key 要重复做很多次
- 配置无法系统化维护

这个仓库把它升级成：

> `.env + servers.conf + register-mcps.sh`

以后如果 token 过期，你通常只需要：

1. 改 `.env`
2. 重新执行 `./register-mcps.sh`

## 安全建议

- 不要把 `.env` 提交到 GitHub
- 不要把 token 直接写在 shell 命令里
- 如果你的 provider 使用短期 token，建议配合系统密钥链或你自己的 token 刷新流程

## 限制说明

- 当前脚本主要面向 Claude Code 的 HTTP MCP
- 它的策略是“重建配置”，不是“热更新正在运行中的连接”
- `.env` 会被 `source`，所以请只加载你信任的本地文件

## 路线图

- 支持更多 MCP 传输类型
- 支持按 profile 分组启停
- 支持从模板生成 `servers.conf`
- 支持 macOS Keychain / `headersHelper` 模式

## 开源许可

MIT

## 免责声明

This project is unofficial and is not affiliated with Anthropic.
