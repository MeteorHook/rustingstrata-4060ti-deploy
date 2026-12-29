# 02 · 实测数据（v1.0.0）

环境：RTX 4060 Ti 8GB（PCIe 4.0 x8），i5-12600KF / 32GB DDR4-3600，RustingStrata 1.9.1 Vulkan，Qwen4-35B Rebel-Think Q3_K_S。
全部为本机实测（curl / `bench` 子命令），非公开数据转述。

## 最终选定档位（2026-12-29 调优后）

```
--ctx 73728 --kv q8 --mtp 2 --vram-margin 768 --chunk 2048 --cache-ram 4096
```

| 指标 | 值 |
|------|----|
| decode（69.6K prompt 深度） | **88.9 tok/s** |
| prefill | 921.5 tok/s（70K 文档首 token ≈ 76 s） |
| MTP draft 接受率 | 87.1% |
| 专家流式带宽 | 39.4 GB/s（CPU 补读瓶颈，跑满） |
| 多轮追问 | 增量 prefill，新增部分秒级 |

对比初始配置（32K + q8 KV + margin 384）的 57.8 tok/s：**+54%**。

## 档位扫描（bench，pp=档位-4K，tg 256，reps 1，q4 KV，margin 768，chunk 2048）

| ctx | prefill (tok/s) | decode (tok/s) | 专家命中率 | 备注 |
|-----|-----------------|----------------|-----------|------|
| 72K | 910.5 | 88.4 | 90.6% | KV 405MB |
| 96K | 830.7 | 62.9 | 88.3% | KV 540MB |

## KV 精度 A/B（72K，MTP2）

| KV | decode | 专家命中率 | 结论 |
|----|--------|-----------|------|
| q4 | 88.4 tok/s | 90.6% | — |
| **q8** | **88.9 tok/s** | 88.7% | **选 q8**：速度持平，精度零妥协 |

瓶颈在 CPU→GPU 专家流式带宽（两档均 ~39 GB/s 跑满），KV 精度不改变 decode。q4 只在 128K+ KV 吃紧的档位才有意义。

## 早期记录（初始 32K 配置，q8 KV，margin 384）

| 配置 | decode |
|------|--------|
| 无 MTP，热稳态长文 | 42.5 tok/s |
| `--mtp 2`，热稳态长文 | 57.8 tok/s（+36%） |
| 冷启动首请求 | 23.5 tok/s |

## 关键机制说明

- 引擎自动混合分层：显存驻留约 2600/10496 个专家，其余从 DDR4 流式补读；KV 越小显存能多驻专家，但 72K 与 96K 之间命中率的差异未转化为速度差异（带宽封顶）。
- 调参教训：`--vram-margin` 过小（384）会显存超卖导致 Vulkan 设备丢失（device lost）；768 稳定。
- 128K 档未实测，按 72K→96K 的衰减趋势预估 55–60 tok/s（标注：未验证）。

## 原始记录

见 [reports/benchmarks.md](reports/benchmarks.md)。
