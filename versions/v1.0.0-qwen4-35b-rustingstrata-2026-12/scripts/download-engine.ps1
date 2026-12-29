# 下载 RustingStrata 1.9.1 引擎并校验 SHA256
# 用法: powershell -File scripts\download-engine.ps1

$dest = "D:\RustingStrata\rustingstrata.exe"
$url  = "https://github.com/RustingStudio/RustingStrata/releases/download/v1.9.1/rustingstrata-windows-x86_64.exe"
$expectedSize   = 42106368
$expectedSHA256 = "2C9495752FB9AFD13D2B0034706C8FE5AC28A8776C359C9DFFEEF1DBAE8821CC"

New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
curl.exe -L --retry 5 --retry-delay 3 -A "Mozilla/5.0" -o $dest $url

$size = (Get-Item $dest).Length
$hash = (Get-FileHash $dest -Algorithm SHA256).Hash
Write-Host "size: $size (expect $expectedSize)"
Write-Host "sha256: $hash"

if ($size -ne $expectedSize -or $hash -ne $expectedSHA256) {
    throw "校验失败：文件不匹配，请勿使用。"
}
Write-Host "校验通过。版本确认: & '$dest' --version"
