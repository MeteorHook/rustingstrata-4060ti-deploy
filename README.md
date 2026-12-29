# RustingStrata 本地部署实录 — RTX 4060 Ti 8GB 跑 Qwen4-35B-A3B Q3 GGUF

记录在一张 **RTX 4060 Ti 8GB** 上，用 **RustingStrata (Vulkan 后端 + MTP2)** 部署 **Qwen4-35B-A3B Rebel-Think Q3_K_S GGUF** 的完整过程与实测数据。Windows 11 Pro，目标是本地 OpenAI 兼容 API。

## 背景：三条优化路线对比

来自同款硬件的公开实测，三条可行路线：

| 路线 | 方案 | 32K 上下文 decode | 备注 |
|------|------|------------------|------|
| 1 | llama.cpp b13045 CUDA + Q3_K_XL | 30.2 tok/s | 公开可复现，速度最低 |
| **2（本文）** | **RustingStrata Vulkan + MTP2 + Q3 GGUF** | **54–58 tok/s** | 不受模型白名单限制，任意 Qwen4 GGUF 可用 |
| 3 | Strata CUDA13 + 压缩 MTP + 白名单 UD-IQ4_XS | 65–71 tok/s | 最快，但权重约 20.5GB，白名单限制，部署最复杂 |

选路线 2 的原因：手头的 Rebel Q3_K_S GGUF 被 Niko1221 Strata 的白名单拒绝加载，而 RustingStrata 直接接受；且 Vulkan 后端单文件部署、无需额外 CUDA/NVRTC 组件。

## 环境

- GPU：RTX 4060 Ti 8GB
- OS：Windows 11 Pro
- 模型：`Qwen4-35B-A3B-Rebel-Think-Q3_K_S.gguf`（MoE，激活约 3B，think 模型，输出含 `reasoning_content`）
- 引擎：RustingStrata v1.9.1（42MB 单文件 exe）

## 部署步骤

### 1. 安装引擎

```powershell
New-Item -ItemType Directory -Force -Path D:\RustingStrata | Out-Null
curl.exe -L --retry 5 --retry-delay 3 -A "Mozilla/5.0" `
  -o D:\RustingStrata\rustingstrata.exe `
  "https://github.com/RustingStudio/RustingStrata/releases/download/v1.9.1/rustingstrata-windows-x86_64.exe"
D:\RustingStrata\rustingstrata.exe --version
```

下载完成后核对文件大小应与 Release 页一致（本例 42,106,368 字节）。Vulkan 后端**不需要** NVRTC DLL。

### 2. 启动服务

```powershell
D:\RustingStrata\rustingstrata.exe serve --gpu --backend vulkan `
  --model "D:\Strata\models\Qwen4-35B-A3B-Rebel-Think-Q3_K_S.gguf" `
  --alias qwen4-35b-rebel `
  --addr 127.0.0.1:8081 `
  --parallel 1 --kv q8 --vram-margin 384 `
  --chunk 1024 --cache-ram 1024 `
  --ctx 32768 --mtp 2
```

参数说明：

| 参数 | 作用 |
|------|------|
| `--backend vulkan` | 用 Vulkan 而非 CUDA，免去 NVRTC 依赖 |
| `--ctx 32768` | 32K 上下文 |
| `--kv q8` | KV cache 8bit 量化，省显存 |
| `--vram-margin 384` | 预留 384MB 显存余量，防 OOM |
| `--chunk 1024` / `--cache-ram 1024` | 分块加载 + 1GB RAM 缓存 |
| `--mtp 2` | 多 token 预测深度 2，核心提速项 |

### 3. 验证

```powershell
curl http://127.0.0.1:8081/v1/models          # 应返回 200 + 模型列表
curl http://127.0.0.1:8081/health
```

注意：若终端走系统代理，curl 本机地址需加 `--noproxy "*"`。

## 实测数据

同参数 A/B 对比（长文本生成，热稳态）：

| 配置 | decode（热稳态） |
|------|-----------------|
| 无 MTP | 42.5 tok/s |
| `--mtp 2` | **57.8 tok/s**（+36%） |

与公开实测的 54–58 tok/s 区间吻合。另有观察：

- 冷启动首请求明显偏慢（本例 23.5 tok/s），第二次请求起进入热稳态。
- 无 MTP 时速度随生成长度上升（短句 ~36 tok/s，长文 ~42.5 tok/s）。
- 引擎接受模型并识别 Vulkan 上的 4060 Ti，无需白名单。

## 登录自启（计划任务）

用 `conhost --headless` 包装隐藏窗口（与 Ollama 等同模式）：

```powershell
$act = New-ScheduledTaskAction -Execute "C:\Windows\System32\conhost.exe" -Argument '--headless powershell -NoProfile -WindowStyle Hidden -Command "D:\RustingStrata\rustingstrata.exe serve --gpu --backend vulkan --model ''D:\Strata\models\Qwen4-35B-A3B-Rebel-Think-Q3_K_S.gguf'' --alias qwen4-35b-rebel --addr 127.0.0.1:8081 --parallel 1 --kv q8 --vram-margin 384 --chunk 1024 --cache-ram 1024 --ctx 32768 --mtp 2"'
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
Register-ScheduledTask -TaskName "RustingStrata" -Action $act -Trigger $trigger -Force
Start-ScheduledTask RustingStrata
```

（完整脚本见 [`scripts/install-autostart.ps1`](scripts/install-autostart.ps1)）

## 接入 OpenAI 兼容客户端

端点即 `http://127.0.0.1:8081/v1/chat/completions`，模型 id `qwen4-35b-rebel`。例如在 CodeBuddy 的 `~/.codebuddy/models.json` 中加一条指向该 URL 的配置即可，配置热重载约 1 秒生效。

## 注意事项

- **think 模型**：回答先输出 `reasoning_content` 再给正文，属于正常行为。
- **显存独占**：同一张 8GB 卡不要同时跑 35B（本服务）和 9B 级模型（如 Ollama），会争抢显存。
- **端口**：8081 与常见服务（Ollama 11434 等）不冲突，可并存但别同时跑模型。

## 仓库结构

```
├── README.md                      # 本文（部署实录）
└── scripts
    ├── serve.ps1                  # 手动启动服务
    └── install-autostart.ps1      # 注册登录自启计划任务
```
