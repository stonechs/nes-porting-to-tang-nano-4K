param(
  [string]$Verilator = "$env:LOCALAPPDATA/oss-cad-suite/bin/verilator_bin.exe",
  [string]$GitBash = 'C:/Program Files/Git/bin/bash.exe',
  [string]$VerilatorRoot = "$env:LOCALAPPDATA/oss-cad-suite/share/verilator",
  [switch]$SharedPPU
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$src = Join-Path $root 'NES/fpganes/src'
$out = Join-Path (& "$root/tools/Get-NesBuildDirectory.ps1") ("sim/verilator_nrom_start_" + (Get-Date -Format yyyyMMdd_HHmmss_fff))
New-Item -ItemType Directory -Force $out | Out-Null
$env:VERILATOR_ROOT = $VerilatorRoot.Replace('\', '/')
$rtl = @('MicroCode.v','apu.v','compat.v','cpu.v','mmu.v','nes.v','ppu.v','rs232c_tx_rx.v') | ForEach-Object { Join-Path $src $_ }
$extraFlags = @()
if ($SharedPPU) {
  $gowinSim = 'C:\Gowin\Gowin_V1.9.11.03_Education_x64\IDE\simlib\gw1n\prim_sim.v'
  if (-not (Test-Path $gowinSim)) { throw "Gowin simulation library not found: $gowinSim" }
  $rtl += @($gowinSim, (Join-Path $src 'NESClockGen.v'))
  $extraFlags = @('-DTEST_SHARED_PPU','-DNES_4K_AUDIO_SLOTS','-DNES_4K_DECODE_SLOT','-UVERILATOR')
}
& $Verilator @extraFlags --cc --exe --main --timing -Wno-fatal -Wno-COMBDLY -Wno-TIMESCALEMOD -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -Wno-CASEINCOMPLETE -CFLAGS '-D_GLIBCXX_USE_CXX11_ABI=0' --top-module nrom_prg_start_tb --Mdir $out @rtl (Join-Path $PSScriptRoot 'nrom_prg_start_tb.sv')
if ($LASTEXITCODE -ne 0) { throw 'Verilator compilation failed' }
Push-Location $out
try { & $GitBash -c 'make -f Vnrom_prg_start_tb.mk SHELL=/usr/bin/bash VERILATOR_ROOT=$VERILATOR_ROOT' } finally { Pop-Location }
if ($LASTEXITCODE -ne 0) { throw 'Simulation build failed' }
& (Join-Path $out 'Vnrom_prg_start_tb.exe')
if ($LASTEXITCODE -ne 0) { throw 'NROM startup simulation failed' }
