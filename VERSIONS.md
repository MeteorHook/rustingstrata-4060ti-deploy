# 版本时间线（VERSIONS）

| 版本 | 时间 | 模型 / 引擎 | 上下文 | 一句话 |
|------|------|------------|--------|--------|
| **v1.1.0** | 2026-12-31 | 同 v1.0.0 + ContextGuardian 压缩代理（8786→8081） | **72K**（超长会话经代理压缩） | 调优二轮：threads 8 **92.8 tok/s（+4.4%）**、采样锁定保守档（评测 90% 通过）、懒加载自启（开机不占显存）+ `--auto-unload 600` |
| **v1.0.0** | 2026-12-29 | Qwen4-35B-A3B Rebel-Think `Q3_K_S` + RustingStrata 1.9.1 Vulkan + MTP2 | **72K** | 白名单外 GGUF 首次跑通；当日调优 32K→72K，**72K decode 88.9 tok/s（q8 KV，prefill 921）** |

## 路线选型（v1.0.0 决策记录）

同款 4060 Ti 8GB 的三条公开实测路线对比：

| 路线 | 方案 | 32K decode | 取舍 |
|------|------|-----------|------|
| 1 | llama.cpp b13045 CUDA + Q3_K_XL | 30.2 tok/s | 公开可复现，最慢 |
| **2（本版）** | RustingStrata Vulkan + MTP2 + Q3 GGUF | 54–58 tok/s | 不受白名单限制，单文件部署 |
| 3 | Strata CUDA13 + 压缩 MTP + 白名单 UD-IQ4_XS | 65–71 tok/s | 最快，但权重 20.5GB、白名单限制、部署最复杂 |

选路线 2：手头 Rebel Q3_K_S 被 Niko1221 Strata 白名单拒绝，RustingStrata 直接接受；部署成本最低。

## 约定

- 旧版本目录只增不改；新版本另起 `versions/vX.Y.Z-<slug>-<yyyy-mm>/`。
- 跨版本对比新增行，不改旧行。
