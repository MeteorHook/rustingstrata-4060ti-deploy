# v1.0.0 · Qwen4-35B Rebel-Think Q3_K_S + RustingStrata 1.9.1 Vulkan

> 日期：2026-12-29 ｜ 状态：已部署并实测 ｜ tag：`v1.0.0-20261229`

## 总览

| 项 | 内容 |
|------|------|
| 模型 | Qwen4-35B-A3B Rebel-Think，`Q3_K_S` GGUF（35B 总参 / 3B 激活 MoE，think 模型） |
| 引擎 | RustingStrata **1.9.1**（42MB 单文件 exe，官方 Release） |
| 后端 | **Vulkan**（无需 NVRTC/CUDA 组件） |
| 上下文 | **72K**（`--ctx 73728`，KV q8） |
| 服务 | OpenAI 兼容 API，`127.0.0.1:8081`，登录自启 |
| 实测 | 32K 初配 57.8 tok/s → **72K 调优后 88.9 tok/s（+54%）**；prefill 921 tok/s |
| 关键结论 | Niko1221 Strata 白名单拒绝的 Rebel Q3_K_S，RustingStrata 直接接受 |

## 文件

- [01-deploy.md](01-deploy.md) — 完整部署过程与参数说明
- [02-benchmarks.md](02-benchmarks.md) — 实测数据（A/B 对比、冷/热稳态）
- [03-findings.md](03-findings.md) — 踩坑与结论
- [scripts/](scripts/) — 下载引擎 / 启动 / 注册自启
- [reports/](reports/) — 实测记录存档

## 一键重建

见仓库根 [REBUILD.md](../../REBUILD.md)。
