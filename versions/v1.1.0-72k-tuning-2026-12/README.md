# v1.1.0 · 72K 调优二轮（threads / 采样 / 懒加载 / 代理架构）

> 2026-12-31。基于 v1.0.0 的 72K 档继续压榨：decode 88.9 → **92.8 tok/s（+4.4%）**，并解决开机加载、闲置占显存、采样失控三个运维问题。

## 实测结论（全部本机 bench / 评测，原始数据在 reports/）

### 1. CPU 线程：`--threads 8` 最优

i5-12600KF（6P+4E，16 逻辑线程）。72K q8 KV MTP2、pp=69632 tg 256：

| --threads | decode | 专家流式带宽 | MTP 接受率 |
|---|---|---|---|
| 6（纯 P-core） | 79.1 tok/s | 35.1 GB/s | 87.1% |
| **8** | **92.8 tok/s** | **41.2 GB/s** | 87.1% |
| 16（默认，全逻辑线程） | 78.1 tok/s | 34.6 GB/s | 85.6% |

与 dev.to 同款文章（13400F）结论一致：E-core/超线程参与拖慢静态行切片（木桶效应），但纯 P-core 吞吐不足，8 线程是甜点。

### 2. 档位：72K 全维度胜出，256K/128K 不值得

| 档位 | 深上下文 decode | 浅上下文 decode (pp=4K) | 专家命中率(浅) | 128K 深 prefill |
|---|---|---|---|---|
| **72K** | **92.8**（69.6K 深） | **100.6** | 92.3% | — |
| 128K | 78.1（122.9K 深） | 90.9 | 87.5% | 742 tok/s，TTFT ≈166s |

128K 的 KV 常驻多吃约 800MB 显存，即使配合压缩代理保持浅上下文 decode 仍 -10 tok/s。**超长会话交给 ContextGuardian 压缩代理，模型档位保持 72K。**

### 3. 采样：保守档实测胜出（10 题 × 3 次：5 JSON 工具调用 + 3 代码 + 2 指令遵循）

| 组合 | 通过率 | 思考 token 中位 | 截断 |
|---|---|---|---|
| Qwen 官方 (t1.0/p0.95/k20) | 87% | 92 | 0 |
| **保守 (t0.7/p0.8/k20)** | **90%** | **65** | 0 |
| 贪婪 (t0) | 87% | 101 | 0 |

服务端锁定：`--temp 0.7 --top-p 0.8 --top-k 20 --min-p 0 --force-sampling --reasoning-effort low`（不锁 seed）。评测脚本 `reports/sampling_eval.py`。

### 4. 运维：懒加载 + 自动卸载 + 代理

- **懒加载**：serve 去掉 `--model`，用 `--router D:\Strata\router.strata` 声明模型路径（见 scripts/router.strata）。开机起服务不占显存，首个聊天请求按需加载。
- **`--auto-unload 600`**：闲置 10 分钟卸载显存（7691 MiB → 919 MiB，实测），新请求自动唤醒。
- **架构**：客户端 → ContextGuardian（8786，长会话压缩 + recall，fail open）→ RustingStrata（8081）。压缩代理只改写上行上下文，不影响采样链路，采样参数无需因代理重测。

#### ContextGuardian 环境参数（2026-12-31 校准，用户级环境变量）

| 参数 | 值 | 说明 |
|---|---|---|
| `GUARDIAN_NUM_CTX` | 73728 | 与引擎 `--ctx 73728` 严格一致（默认 32768 会提前一半压缩） |
| `GUARDIAN_CHARS_PER_TOKEN` | **2.3** | token 估算校准：默认 3.5 是英文值，中文会话会低估约 2 倍导致压缩过晚；2.3 为"中文+代码混合负载"折中（纯中文建议 1.8，纯代码可 3.0+） |
| `GUARDIAN_SUMMARY_REASONING_EFFORT` | low | 摘要请求锁定低思考档 |
| `GUARDIAN_COMPACT_THRESHOLD` | 0.85 | 窗口 85% 触发压缩（默认值） |
| `GUARDIAN_RESERVE_OUTPUT` | 8192 | 压缩摘要输出预留（默认值） |
| `GUARDIAN_UPSTREAM_TIMEOUT` | 600s（默认） | 60K 转录摘要约 90s，充裕 |

踩坑：设完用户级环境变量后，计划任务拉起的旧进程读不到新值，必须杀掉 `context-guardian` 进程重启，再用 `context-guardian-doctor` 验证 `num_ctx 73728`。
- **踩坑**：改自启命令后旧进程可能残留占用 8081，导致新任务静默失败——注册后必须 `Stop-Process -Name rustingstrata` 清理再验证。

### 5. MTP 复测（2026-12-31，72K q8 threads8，pp=69632 tg 256）

| `--mtp` | decode | prefill | 草稿接受率 | 专家命中率 |
|---|---|---|---|---|
| 0（关闭） | 21.0 tok/s | 507.7 | — | 93.9% |
| 1 | 55.4 tok/s | 589.1 | 128/128 (100%) | 91.5% |
| **2** | **84.4 tok/s** | **750.9** | 162/186 (87.1%) | 88.7% |
| 3 | 42.4 tok/s | 580.8 | 163/279 (58.4%) | 85.3% |

**mtp2 确认最优**：mtp3 接受率坍塌到 58% 白烧验证步、decode 腰斩；关闭 MTP 仅 21 tok/s（mtp2 的 1/4）。论坛帖"8GB 混合卸载别开 MTP"在 Vulkan 后端不成立（该结论基于 CUDA）。原始 JSON：`reports/bench_mtp_{0,1,2,3}.json`。

## 落地配置（当前运行中）

```
rustingstrata.exe serve --gpu --backend vulkan --router D:\Strata\router.strata
  --addr 127.0.0.1:8081 --parallel 1 --kv q8 --vram-margin 768
  --chunk 2048 --cache-ram 4096 --ctx 73728 --mtp 2 --threads 8
  --auto-unload 600
  --temp 0.7 --top-p 0.8 --top-k 20 --min-p 0 --force-sampling --reasoning-effort low
```

## scripts/

- `serve.ps1` — 手动启动（直载模型，调试用）
- `install-autostart.ps1` — 注册懒加载自启计划任务
- `router.strata` — router 声明文件（部署时复制到 D:\Strata\router.strata）

## reports/

- `bench_threads_{6,8,16}.json` — 线程对比原始数据
- `bench_{72k_shallow,128k_shallow,128k_deep}.json` — 档位对比原始数据
- `bench_mtp_{0,1,2,3}.json` — MTP 复测原始数据
- `sampling_eval.py` / `sampling_eval_report.json` — 采样评测脚本与明细
