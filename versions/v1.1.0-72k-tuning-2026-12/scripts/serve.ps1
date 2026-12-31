# v1.1.0 手动启动 RustingStrata（72K, threads 8, 采样锁定, MTP2）
# 2026-12-31 调优后档位：threads 8 → decode 92.8 tok/s（详见 ../01-tuning.md）
# 用法: powershell -File scripts\serve.ps1
$engine = "D:\RustingStrata\rustingstrata.exe"
$model  = "D:\Strata\models\Qwen4-35B-A3B-Rebel-Think-Q3_K_S.gguf"

& $engine serve --gpu --backend vulkan `
  --model $model `
  --alias qwen4-35b-rebel `
  --addr 127.0.0.1:8081 `
  --parallel 1 --kv q8 --vram-margin 768 `
  --chunk 2048 --cache-ram 4096 `
  --ctx 73728 --mtp 2 --threads 8 `
  --temp 0.7 --top-p 0.8 --top-k 20 --min-p 0 --force-sampling --reasoning-effort low
