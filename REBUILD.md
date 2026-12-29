# 从零重建手册（REBUILD）

C 盘全毁 / 换机后，按本手册可完整重建 v1.0.0 的部署。

## 1. 硬件前提

- NVIDIA GeForce RTX 4060 Ti 8GB（或同档 8GB 显存卡）
- Windows 11 Pro
- 模型 GGUF 已有（约 16GB 级，Q3_K_S）或按下文重新下载

## 2. 安装引擎（RustingStrata 1.9.1）

官方 Release 单文件，42MB，无需 NVRTC / CUDA 组件（Vulkan 后端）：

```powershell
New-Item -ItemType Directory -Force -Path D:\RustingStrata | Out-Null
curl.exe -L --retry 5 --retry-delay 3 -A "Mozilla/5.0" `
  -o D:\RustingStrata\rustingstrata.exe `
  "https://github.com/RustingStudio/RustingStrata/releases/download/v1.9.1/rustingstrata-windows-x86_64.exe"
D:\RustingStrata\rustingstrata.exe --version
```

验收：`--version` 输出 1.9.1；文件大小应为 **42,106,368 字节**。

## 3. 获取模型权重

本机已有：`D:\Strata\models\Qwen4-35B-A3B-Rebel-Think-Q3_K_S.gguf`

如需重新获取，来源按当时公开渠道下载（ModelScope / Hugging Face 的 Qwen4-35B-A3B-Rebel-Think Q3_K_S GGUF）。
**验收**：下载后核对 SHA256（记录于本版本 reports/，若缺失则下载页哈希为准）。

## 4. 启动服务

```powershell
powershell -File versions\v1.0.0-qwen4-35b-rustingstrata-2026-12\scripts\serve.ps1
```

参数要点（完整说明见 01-deploy.md）：
`--backend vulkan --ctx 73728 --kv q8 --vram-margin 768 --chunk 2048 --cache-ram 4096 --mtp 2 --addr 127.0.0.1:8081`

## 5. 验收清单

| 步骤 | 命令 | 预期 |
|------|------|------|
| 引擎识别 | 启动日志 | Vulkan 识别 4060 Ti，模型被接受 |
| 服务存活 | `curl http://127.0.0.1:8081/health` | 200 |
| 模型列表 | `curl http://127.0.0.1:8081/v1/models` | 200，含 `qwen4-35b-rebel`，`n_ctx: 73728` |
| 首请求 | chat/completions 短请求 | 正常返回（冷启动约 13–24 tok/s，模型加载期） |
| 热稳态 | 长文生成（max_tokens ≥ 800） | MTP2 下 **≥ 80 tok/s** |

注意：本机走系统代理时，curl 访问 127.0.0.1 需加 `--noproxy "*"`。

## 6. 注册登录自启（可选）

```powershell
powershell -File versions\v1.0.0-qwen4-35b-rustingstrata-2026-12\scripts\install-autostart.ps1
```

## 7. 接入客户端

OpenAI 兼容端点：`http://127.0.0.1:8081/v1/chat/completions`，模型 id `qwen4-35b-rebel`。
