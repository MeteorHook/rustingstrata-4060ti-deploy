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

## 服务响应快照（/v1/models）

- id: `qwen4-35b-rebel`，owned_by: `strata`
- meta: `n_ctx: 32768`，`n_ctx_train: 1048576`
- meta: `reasoning_effort: ["off","low","high","xhigh"]`

## 测试请求样例

- 冷启动/短句：`"Say hello in Chinese, one short sentence."`
- 长文 A：`"Write a 300-word story about a robot learning to paint."`（800 tokens）
- 长文 B：`"Explain how photosynthesis works, about 300 words."`（800 tokens，MTP2 档）

温度 0.7，`--parallel 1`。
