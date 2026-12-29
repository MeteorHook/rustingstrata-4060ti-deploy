# 实测原始记录（v1.0.0）

日期：2026-12-29。记录方式：curl 调用 OpenAI 兼容端点，读取响应 `timings.predicted_per_second`。

## 序列记录（按实际测试顺序）

| # | 阶段 | 请求类型 | max_tokens | MTP | decode (tok/s) |
|---|------|---------|-----------|-----|----------------|
| 1 | 无 MTP | 冷启动·短句 | 120 | off | 23.5 |
| 2 | 无 MTP | 热稳态·短句 | 200 | off | 36.3 |
| 3 | 无 MTP | 热稳态·长文（robot painting story） | 800 | off | 42.5 |
| 4 | MTP2 | 重启后冷启动首请求 | 800 | 2 | —（仅确认跑通） |
| 5 | MTP2 | 热稳态·长文（photosynthesis） | 800 | 2 | 57.8 |

## 引擎身份物证（engine-manifest）

| 项 | 值 |
|----|----|
| 引擎 | RustingStrata 1.9.1 |
| 来源 | https://github.com/RustingStudio/RustingStrata/releases/download/v1.9.1/rustingstrata-windows-x86_64.exe |
| 文件大小 | 42,106,368 字节 |
| SHA256 | `2C9495752FB9AFD13D2B0034706C8FE5AC28A8776C359C9DFFEEF1DBAE8821CC` |

- id: `qwen4-35b-rebel`，owned_by: `strata`
- meta: `n_ctx: 73728`（2026-12-29 调优后；初部署为 32768），`n_ctx_train: 1048576`
- meta: `reasoning_effort: ["off","low","high","xhigh"]`

## 测试请求样例

- 冷启动/短句：`"Say hello in Chinese, one short sentence."`
- 长文 A：`"Write a 300-word story about a robot learning to paint."`（800 tokens）
- 长文 B：`"Explain how photosynthesis works, about 300 words."`（800 tokens，MTP2 档）

温度 0.7，`--parallel 1`。

## 2026-12-29 晚·档位调优（bench 子命令，--gpu，reps 1）

命令模板：`rustingstrata bench --gpu --model <GGUF> --ctx <CTX> --pp <CTX-4096> --tg 256 --reps 1 --kv <KV> --mtp 2 --vram-margin 768 --chunk 2048`

| # | ctx | KV | prefill (tok/s) | decode (tok/s) | 专家命中 | 专家带宽 |
|---|-----|----|-----------------|----------------|---------|---------|
| 6 | 98304 (96K) | q4 | 830.7 | 62.9 | 88.3% | 27.9 GB/s |
| 7 | 73728 (72K) | q4 | 910.5 | 88.4 | 90.6% | 39.2 GB/s |
| 8 | 73728 (72K) | q8 | 921.5 | 88.9 | 88.7% | 39.4 GB/s |

MTP 接受率：#6 85.6%（161/188），#7 84.2%（160/190），#8 87.1%（162/186）。

失败样本：margin 384 + chunk 4096 跑 96K 显存超卖 348MB → Vulkan `device lost`；改 margin 768 / chunk 2048 后稳定。

## 最终配置（serve，2026-12-29 生效）

```
serve --gpu --backend vulkan --model <Rebel Q3_K_S> --alias qwen4-35b-rebel
  --addr 127.0.0.1:8081 --parallel 1 --kv q8 --vram-margin 768
  --chunk 2048 --cache-ram 4096 --ctx 73728 --mtp 2
```

服务验证：`/v1/models` 返回 `n_ctx: 73728`；烟测冷启动首请求 13.5 tok/s（模型加载期，属正常）。

## 服务响应快照（/v1/models，2026-12-29 更新）
