# 手动启动 RustingStrata（Qwen4-35B Rebel Q3_K_S, Vulkan, MTP2, 32K ctx）
# 用法: powershell -File scripts\serve.ps1
$engine = "D:\RustingStrata\rustingstrata.exe"
$model  = "D:\Strata\models\Qwen4-35B-A3B-Rebel-Think-Q3_K_S.gguf"

& $engine serve --gpu --backend vulkan `
  --model $model `
  --alias qwen4-35b-rebel `
  --addr 127.0.0.1:8081 `
  --parallel 1 --kv q8 --vram-margin 384 `
  --chunk 1024 --cache-ram 1024 `
  --ctx 32768 --mtp 2
