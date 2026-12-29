# 手动启动 RustingStrata（Qwen4-35B Rebel Q3_K_S, Vulkan, 72K ctx, q8 KV, MTP2）
# 2026-12-29 实测选定档位：72K decode 88.9 tok/s（详见 02-benchmarks.md）
# 用法: powershell -File scripts\serve.ps1
$engine = "D:\RustingStrata\rustingstrata.exe"
$model  = "D:\Strata\models\Qwen4-35B-A3B-Rebel-Think-Q3_K_S.gguf"

& $engine serve --gpu --backend vulkan `
  --model $model `
  --alias qwen4-35b-rebel `
  --addr 127.0.0.1:8081 `
  --parallel 1 --kv q8 --vram-margin 768 `
  --chunk 2048 --cache-ram 4096 `
  --ctx 73728 --mtp 2
