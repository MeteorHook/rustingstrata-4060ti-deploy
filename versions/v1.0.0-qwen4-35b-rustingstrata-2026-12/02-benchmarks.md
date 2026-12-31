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

## 采样组合实测（2026-12-31，72K threads 8，10 题 × 3 次：5 JSON 工具调用 + 3 代码 + 2 指令遵循）

| 组合 | 通过率 | 思考 token 中位 | 截断 |
|---|---|---|---|
| Qwen 官方 (t1.0/p0.95/k20) | 87% | 92 | 0 |
| **保守 (t0.7/p0.8/k20)** | **90%** | **65** | 0 |
| 贪婪 (t0) | 87% | 101 | 0 |

**选定保守档**，服务端锁定：`--temp 0.7 --top-p 0.8 --top-k 20 --min-p 0 --force-sampling --reasoning-effort low`（不锁 seed，保留多样性）。原始报告：`reports/sampling_eval_report.json`。

## 甜品档位对比：72K vs 128K（2026-12-31，threads 8，q8 KV，MTP2）

| 档位 | 深上下文 decode | 浅上下文 decode (pp=4K) | 专家命中率(浅) | 128K 深 prefill |
|---|---|---|---|---|
| **72K** | **92.8**（69.6K 深） | **100.6** | 92.3% | — |
| 128K | 78.1（122.9K 深） | 90.9 | 87.5% | 742.1 tok/s，首 token ≈166s |

结论：**72K 全维度胜出**——128K 的 KV 常驻多吃约 800MB 显存，即使配合压缩代理保持浅上下文，decode 仍 -10 tok/s；深度场景 -15 tok/s 且 TTFT 166 秒。超长会话用 ContextGuardian 压缩代理解决，模型档位保持 72K。原始 JSON：`reports/bench_{72k_shallow,128k_shallow,128k_deep}.json`。

## 线程对比（2026-12-31，72K q8 KV MTP2，pp=69632 tg 256 reps 1）

| --threads | decode | 专家流式带宽 | MTP 接受率 | 备注 |
|---|---|---|---|---|
| 6（纯 P-core） | 79.1 tok/s | 35.1 GB/s | 87.1% | 木桶效应不存在，但吞吐不足 |
| **8** | **92.8 tok/s** | **41.2 GB/s** | 87.1% | **选定**：比默认 +4.4% |
| 16（默认，全逻辑线程） | 78.1 tok/s | 34.6 GB/s | 85.6% | E-core + 超线程兄弟核拖慢切片 |

原始 JSON：`reports/bench_threads_{6,8,16}.json`。

## 关键机制说明

- 引擎自动混合分层：显存驻留约 2600/10496 个专家，其余从 DDR4 流式补读；KV 越小显存能多驻专家，但 72K 与 96K 之间命中率的差异未转化为速度差异（带宽封顶）。
- 调参教训：`--vram-margin` 过小（384）会显存超卖导致 Vulkan 设备丢失（device lost）；768 稳定。
- 128K 档未实测，按 72K→96K 的衰减趋势预估 55–60 tok/s（标注：未验证）。

## 原始记录

见 [reports/benchmarks.md](reports/benchmarks.md)。
