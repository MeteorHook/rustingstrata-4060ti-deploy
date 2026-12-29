# local_model · 本地模型部署存档

> GitHub: https://github.com/MeteorHook/rustingstrata-4060ti-deploy
>
> 一台 **RTX 4060 Ti 8GB** 的 Windows 11 机器。每次部署换代就在这里加一个版本：当时跑什么模型、用什么引擎、能开多大上下文、实际多快、踩了哪些坑。

**不是"最新版教程"，而是带日期的存档。** 旧版本保留原样，新版本另起目录；每个数字都来自本机实测，能追到对应版本的 `reports/`。

参考模式：[zkkk9555/local_model](https://github.com/zkkk9555/local_model)（同款 4060 Ti 8GB 的岁月史书）。

## 现在（v1.0.0 · 2026-12-29）

| 项 | 内容 |
|------|------|
| 模型 | **Qwen4-35B-A3B** Rebel-Think（35B 总参 / 3B 激活 MoE），`Q3_K_S` GGUF |
| 引擎 | **RustingStrata 1.9.1**（42MB 单文件，Vulkan 后端，无需 NVRTC） |
| 上下文 | **72K**（`--ctx 73728`，KV q8） |
| 服务 | OpenAI 兼容 API，`127.0.0.1:8081`，登录自启（计划任务） |
| 实测 | 72K decode **88.9 tok/s**（MTP2 + q8 KV），prefill 921 tok/s；初配 32K 为 57.8 |
| 结论 | Niko1221 Strata 白名单拒绝的 Rebel Q3_K_S，RustingStrata 直接接受并跑通 |

**从零重建**：见 [REBUILD.md](REBUILD.md)。
**版本时间线**：见 [VERSIONS.md](VERSIONS.md)。

## 仓库结构

```
rustingstrata-4060ti-deploy/
├── README.md            ← 本文件：总索引
├── REBUILD.md           ← 从零重建手册（引擎/权重/步骤/验收）
├── VERSIONS.md          ← 版本时间线 + 跨版本对比
├── hardware/            ← 机器硬件档案（只增不改）
│   └── 2026-12-29-rtx4060ti-8g.md
└── versions/
    └── v1.0.0-qwen4-35b-rustingstrata-2026-12/
        ├── README.md         ← 本版本总览
        ├── 01-deploy.md      ← 完整部署过程
        ├── 02-benchmarks.md  ← 实测数据
        ├── 03-findings.md    ← 踩坑与结论
        ├── scripts/          ← 启动 / 自启注册 / 引擎下载
        └── reports/          ← 原始实测记录
```

> 注意：`models/`、`engines/`、`logs/` 被 .gitignore 排除，**仓库不含任何权重或二进制**。重建时按 [REBUILD.md](REBUILD.md) 重新下载。

## 数据口径

- "已验证"指本机实际运行并留下记录，不是"理论上支持"。
- 速度单位 tok/s；冷启动首请求与热稳态分开记录。
- 未实测的项目标注"未验证"，不把公开数据当本机承诺。

## 许可

本仓库自己的文档与脚本：MIT。模型权重归其原作者所有，仓库不分发权重。
