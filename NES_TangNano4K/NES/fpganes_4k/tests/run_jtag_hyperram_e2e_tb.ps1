param(
  [int]$TckKhz = 1000,
  [string]$Rom = "",
  [string]$Verilator = "$env:LOCALAPPDATA/oss-cad-suite/bin/verilator_bin.exe",
  [string]$GitBash = "C:/Program Files/Git/bin/bash.exe",
  [string]$VerilatorRoot = "$env:LOCALAPPDATA/oss-cad-suite/share/verilator"
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$src = Join-Path $root 'NES/fpganes/src'
$out = Join-Path (& "$root/tools/Get-NesBuildDirectory.ps1") 'sim/verilator_jtag_hyperram_e2e_abi0'
New-Item -ItemType Directory -Force $out | Out-Null
$env:VERILATOR_ROOT = $VerilatorRoot.Replace('\', '/')
& $Verilator --cc --exe --main --timing -Wno-fatal -Wno-COMBDLY -Wno-TIMESCALEMOD -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -Wno-CASEINCOMPLETE -CFLAGS '-D_GLIBCXX_USE_CXX11_ABI=0' --top-module jtag_hyperram_e2e_tb --Mdir $out (Join-Path $src 'litex_hyperram_core.v') (Join-Path $src 'NES4KLiteXHyperRAM.v') (Join-Path $src 'NESClockGen.v') (Join-Path $src 'NES4KJtagRomBridge.v') (Join-Path $src 'jtag_loader/jtag_user1_word_loader_sync_ip.v') (Join-Path $src 'jtag_loader/jtag_user1_word_loader_ram.v') (Join-Path $PSScriptRoot 'jtag_hyperram_e2e_tb.sv')
if ($LASTEXITCODE -ne 0) { throw 'Verilator compilation failed' }
# Git Bash provides make and the Unix shell expected by the generated makefile.
# ABI=0 matches the installed Windows OSS CAD Suite C++ runtime on this host.
Push-Location $out
try { & $GitBash -c 'make -f Vjtag_hyperram_e2e_tb.mk SHELL=/usr/bin/bash VERILATOR_ROOT=$VERILATOR_ROOT' } finally { Pop-Location }
if ($LASTEXITCODE -ne 0) { throw 'Simulation build failed' }
if (-not $Rom) { $Rom = Join-Path $root 'roms/balloon.NES' }
$Rom = (Resolve-Path -LiteralPath $Rom).Path
& (Join-Path $out 'Vjtag_hyperram_e2e_tb.exe') "+ROM=$Rom" "+TCK_KHZ=$TckKhz"
if ($LASTEXITCODE -ne 0) { throw 'Simulation failed' }
