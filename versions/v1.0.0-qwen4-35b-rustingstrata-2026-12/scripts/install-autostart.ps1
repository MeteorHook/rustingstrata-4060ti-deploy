# 注册登录自启计划任务（隐藏窗口，conhost --headless 包装）
# 用法: powershell -File scripts\install-autostart.ps1
# 已存在同名任务会被覆盖（-Force）。

$engine = "D:\RustingStrata\rustingstrata.exe"
$model  = "D:\Strata\models\Qwen4-35B-A3B-Rebel-Think-Q3_K_S.gguf"

$act = New-ScheduledTaskAction -Execute "C:\Windows\System32\conhost.exe" `
  -Argument ('--headless powershell -NoProfile -WindowStyle Hidden -Command "' + $engine +
    ' serve --gpu --backend vulkan --model ''''' + $model + ''''' --alias qwen4-35b-rebel' +
    ' --addr 127.0.0.1:8081 --parallel 1 --kv q8 --vram-margin 768' +
    ' --chunk 2048 --cache-ram 4096 --ctx 73728 --mtp 2"')

$trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME

Register-ScheduledTask -TaskName "RustingStrata" `
  -Action $act -Trigger $trigger `
  -Description "RustingStrata 1.9.1 Vulkan serve (Qwen4-35B Rebel Q3_K_S, 72K ctx q8 KV, MTP2, port 8081)" `
  -Force | Out-Null

Write-Host "任务已注册，启动服务..."
Start-ScheduledTask RustingStrata
Write-Host "稍等约 20-30 秒后验证: curl http://127.0.0.1:8081/v1/models"
