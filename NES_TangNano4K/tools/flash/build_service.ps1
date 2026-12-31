param([string]$Cc65 = 'D:\2026work\6502\third_party\cc65\bin')
$ErrorActionPreference = 'Stop'
$output = & "$PSScriptRoot/../Get-NesBuildDirectory.ps1"
New-Item -ItemType Directory -Force $output | Out-Null
& "$Cc65/ca65.exe" "$PSScriptRoot/service.s" -o "$output/service.o"
if ($LASTEXITCODE) {throw '6502 assembly failed'}
& "$Cc65/ld65.exe" -C "$PSScriptRoot/service.cfg" -o "$output/service.bin" "$output/service.o"
if ($LASTEXITCODE -or (Get-Item "$output/service.bin").Length -ne 1024) {throw '6502 link failed'}
Write-Host "Built $output/service.bin"
