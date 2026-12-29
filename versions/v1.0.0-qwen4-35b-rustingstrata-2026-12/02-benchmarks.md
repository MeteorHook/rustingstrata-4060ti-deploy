# 02 · 实测数据（v1.0.0）

环境：RTX 4060 Ti 8GB，RustingStrata 1.9.1 Vulkan，Qwen4-35B Rebel-Think Q3_K_S，`--ctx 32768 --kv q8`。
全部为本机实测（curl → OpenAI 兼容端点），非公开数据转述。

## 核心对比：MTP 开关（长文生成，热稳态）

| 配置 | decode | 提升 |
|------|--------|------|
| 无 MTP | 42.5 tok/s | — |
| `--mtp 2` | **57.8 tok/s** | **+36%** |

与公开同卡实测区间 54–58 tok/s 吻合。

## 冷启动 vs 热稳态

| 请求 | decode |
|------|--------|
| 冷启动首请求（无 MTP） | 23.5 tok/s |
| 热稳态短生成（无 MTP） | 36.3 tok/s |
| 热稳态长生成 800 tokens（无 MTP） | 42.5 tok/s |

## 观察记录

- 无 MTP 时 decode 随生成长度上升：短句 ~36 → 长文 ~42.5 tok/s。
- MTP2 下长生成 57.8 tok/s；MTP 开销在短请求上收益不明显（短请求样本未单独实测，标注：未验证）。
- prefill 速度、峰值显存（nvidia-smi 采样）：未记录，标注：未验证。

## 原始记录

见 [reports/benchmarks.md](reports/benchmarks.md)。
