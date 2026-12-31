param([string]$Cc65 = 'D:\2026work\6502\third_party\cc65\bin', [switch]$BootOnly)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$src = Join-Path $root 'NES/fpganes/src'
$build = & "$root/tools/Get-NesBuildDirectory.ps1"
$env:VERILATOR_ROOT = "$env:LOCALAPPDATA/oss-cad-suite/share/verilator".Replace('\','/')
$verilator = "$env:LOCALAPPDATA/oss-cad-suite/bin/verilator_bin.exe"
function Invoke-FlashTest([string]$Top, [string[]]$Files) {
    $sim = Join-Path $build ("sim/" + $Top + "_" + (Get-Date -Format yyyyMMdd_HHmmss_fff))
    New-Item -ItemType Directory -Path $sim -Force | Out-Null
    $rtl = $Files | ForEach-Object { Join-Path $src $_ }
    & $verilator --cc --exe --main --timing -DNES_4K_FLASH -DNES_4K_CPU_CART -Wno-fatal -Wno-WIDTH -Wno-PINMISSING -Wno-TIMESCALEMOD -Wno-COMBDLY -Wno-CASEINCOMPLETE -CFLAGS '-D_GLIBCXX_USE_CXX11_ABI=0' --top-module $Top --Mdir $sim @rtl $gowinSim "$PSScriptRoot/$Top.sv"
    if ($LASTEXITCODE) {throw "$Top elaboration failed"}
    Push-Location $sim
    try {
        & 'C:/Program Files/Git/bin/bash.exe' -c ('make -j4 -f V' + $Top + '.mk SHELL=/usr/bin/bash VERILATOR_ROOT=$VERILATOR_ROOT')
        if ($LASTEXITCODE) {throw "$Top compilation failed"}
        if ($Top -eq 'flash_boot_tb') {
            & py -3.12 -B "$PSScriptRoot/make_mapper_fixture.py" $sim
            if ($LASTEXITCODE) {throw 'Mapper fixture failed'}
            & "$sim/V$Top.exe" +MMC1 +IMAGE=mapper1.bin +CORRUPT
            if ($LASTEXITCODE) {throw 'Bad chain regression failed'}
            & "$sim/V$Top.exe" +MMC1 +IMAGE=mapper1.bin
            if ($LASTEXITCODE) {throw 'MMC1 regression failed'}
            & "$sim/V$Top.exe" +MMC1 +IMAGE=mapper1.bin +DELETE
            if ($LASTEXITCODE) {throw 'Multi-slot delete regression failed'}
            & "$sim/V$Top.exe" +IMAGE=mapper2.bin
            if ($LASTEXITCODE) {throw 'UxROM regression failed'}
        }
        & "$sim/V$Top.exe" "+ROM=$build/service.bin"
        if ($LASTEXITCODE) {throw "$Top failed"}
        if ($Top -eq 'flash_boot_tb') {
            & "$sim/V$Top.exe" +DELETE
            if ($LASTEXITCODE) {throw 'Menu delete regression failed'}
            & "$sim/V$Top.exe" +DELETE +LAST
            if ($LASTEXITCODE) {throw 'Last game delete regression failed'}
        }
    } finally {Pop-Location}
}
& "$root/tools/flash/build_boot.ps1" -Cc65 $Cc65
$gowinSim = 'C:/Gowin/Gowin_V1.9.11.03_Education_x64/IDE/simlib/gw1n/prim_sim.v'
$flash = @('NES4KSpiShift.v','NES4KFlashBoot.v','NES4KBootRom.v','MicroCode.v','apu.v','compat.v','cpu.v','mmu.v','nes.v','ppu.v','rs232c_tx_rx.v')
if (!$BootOnly) {
    & "$root/tools/flash/build_service.ps1" -Cc65 $Cc65
    Invoke-FlashTest 'flash_cpu_tb' $flash
}
Invoke-FlashTest 'flash_boot_tb' ($flash + 'NES4KJtagRomBridge.v' + 'NES4KJoypadPort.v')
