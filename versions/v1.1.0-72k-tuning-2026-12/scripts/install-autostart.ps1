# v1.1.0 注册登录自启计划任务（懒加载：启动不装模型，首个请求经 router 加载）
# 2026-12-31：--threads 8（92.8 tok/s 实测最优）、--auto-unload 600（闲置卸显存）、采样锁定
# 用法: powershell -File scripts\install-autostart.ps1
# 已存在同名任务会被覆盖（-Force）。

$engine = "D:\RustingStrata\rustingstrata.exe"
$router = "D:\Strata\router.strata"

$act = New-ScheduledTaskAction -Execute "C:\Windows\System32\conhost.exe" `
  -Argument ('--headless powershell -NoProfile -WindowStyle Hidden -Command "' + $engine +
    ' serve --gpu --backend vulkan --router ''''' + $router + ''''' --addr 127.0.0.1:8081 --parallel 1 --kv q8 --vram-margin 768' +
    ' --chunk 2048 --cache-ram 4096 --ctx 73728 --mtp 2 --threads 8 --auto-unload 600' +
    ' --temp 0.7 --top-p 0.8 --top-k 20 --min-p 0 --force-sampling --reasoning-effort low"')

$trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME

Register-ScheduledTask -TaskName "RustingStrata" `
  -Action $act -Trigger $trigger `
  -Description "RustingStrata 1.9.1 Vulkan serve (lazy-load router, --threads 8, --auto-unload 600, 72K ctx q8 KV, MTP2, sampling locked, port 8081)" `
  -Force | Out-Null

Write-Host "任务已注册，启动服务..."
Start-ScheduledTask RustingStrata
Write-Host "首请求触发模型加载后验证: curl http://127.0.0.1:8081/v1/models"
