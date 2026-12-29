# 01 · 部署过程（v1.0.0）

## 背景

手头已有 `Qwen4-35B-A3B-Rebel-Think-Q3_K_S.gguf`（位于 `D:\Strata\models`），但 Niko1221 Strata 引擎的白名单拒绝加载该 GGUF。调研后选定 RustingStrata（Vulkan 后端）：公开实测同卡 32K 54–58 tok/s，且支持任意 Qwen4 GGUF。

## 1. 安装引擎

官方 Release 单文件，无需 NVRTC DLL（Vulkan 后端）：

```powershell
New-Item -ItemType Directory -Force -Path D:\RustingStrata | Out-Null
curl.exe -L --retry 5 --retry-delay 3 -A "Mozilla/5.0" `
  -o D:\RustingStrata\rustingstrata.exe `
  "https://github.com/RustingStudio/RustingStrata/releases/download/v1.9.1/rustingstrata-windows-x86_64.exe"
```

下载完成核对：42,106,368 字节，与 Release 页一致；`--version` 输出 1.9.1。

也可用本目录脚本：`scripts/download-engine.ps1`。

## 2. 启动服务（逐步验收）

按"一次只测一个变量"的顺序：先无 MTP 跑通，再重启加 `--mtp 2` 做 A/B。

```powershell
D:\RustingStrata\rustingstrata.exe serve --gpu --backend vulkan `
  --model "D:\Strata\models\Qwen4-35B-A3B-Rebel-Think-Q3_K_S.gguf" `
  --alias qwen4-35b-rebel `
  --addr 127.0.0.1:8081 `
  --parallel 1 --kv q8 --vram-margin 768 `
  --chunk 2048 --cache-ram 4096 `
  --ctx 73728 --mtp 2
```

### 参数说明（2026-12-29 档位调优后）

| 参数 | 作用 |
|------|------|
| `--backend vulkan` | Vulkan 而非 CUDA，免去 NVRTC 依赖 |
| `--ctx 73728` | 72K 上下文（实测甜点档，decode 88.9 tok/s） |
| `--kv q8` | KV cache 8bit 量化（72K 档仅 810MB，q8 与 q4 同速，取精度） |
| `--vram-margin 768` | 显存余量；384 会超卖导致 Vulkan device lost |
| `--chunk 2048` | prefill 分块 |
| `--cache-ram 4096` | 4GB RAM 缓存（专家流式补读） |
| `--mtp 2` | 多 token 预测深度 2（接受率 ~87%） |
| `--parallel 1` | 单并发，独占显存 |

调优过程与 32K/72K/96K 对比见 [02-benchmarks.md](02-benchmarks.md)。

### 启动验收

- 引擎日志：模型被接受，Vulkan 识别 4060 Ti
- `curl http://127.0.0.1:8081/health` → 200
- `curl http://127.0.0.1:8081/v1/models` → 200，`n_ctx: 32768`，支持 reasoning_effort off/low/high/xhigh

## 3. 功能请求验证

```powershell
$body = @{ model = "qwen4-35b-rebel"; messages = @(@{ role = "user"; content = "1+1=?" }); max_tokens = 16 } | ConvertTo-Json -Depth 5
Set-Content -Path $env:TEMP\req.json -Value $body -Encoding utf8
curl.exe -s --noproxy "*" http://127.0.0.1:8081/v1/chat/completions `
  -H "Content-Type: application/json" --data-binary "@$env:TEMP\req.json"
```

## 4. 注册登录自启

`scripts/install-autostart.ps1`：conhost `--headless` 包装隐藏窗口，注册计划任务 `RustingStrata`（AtLogOn 触发），与 Ollama / ContextGuardian 同模式。

```powershell
Start-ScheduledTask RustingStrata   # 手动启动
```

## 5. 接入客户端

OpenAI 兼容端点 `http://127.0.0.1:8081/v1/chat/completions`，模型 id `qwen4-35b-rebel`。CodeBuddy 在 `~/.codebuddy/models.json` 加一条指向该 URL 的配置即可，配置热重载约 1 秒生效。
