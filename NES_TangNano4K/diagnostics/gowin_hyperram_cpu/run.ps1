param([string]$MarioRom)
$ErrorActionPreference='Stop'
$project=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$repo=(Resolve-Path (Join-Path $project '..')).Path
$src=Join-Path $project 'NES/fpganes/src'
$snapshot=Join-Path $PSScriptRoot 'rtl_snapshot'
$tools=Join-Path $env:LOCALAPPDATA 'oss-cad-suite'
$verilator=Join-Path $tools 'bin/verilator_bin.exe'
$runtime=Join-Path $tools 'share/verilator'
$vswhere=Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Microsoft Visual Studio/Installer/vswhere.exe'
$vs=(& $vswhere -latest -products '*' -property installationPath | Select-Object -First 1)
if(!$vs){throw 'Visual Studio C++ tools not found'}
$vsdev=Join-Path $vs 'Common7/Tools/VsDevCmd.bat'
$out=Join-Path $repo ('build/gowin_hyperram_cpu_tests/'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
New-Item -ItemType Directory -Force $out | Out-Null
$env:VERILATOR_ROOT=$runtime
function Build-Test([string]$top,[string[]]$files) {
  $dir=Join-Path $out $top
  New-Item -ItemType Directory -Force $dir | Out-Null
  & $verilator --cc --exe --main --timing -Wno-fatal --top-module $top --Mdir $dir @files | Out-Host
  if($LASTEXITCODE -ne 0){throw "Verilator failed: $top"}
  Set-Content (Join-Path $dir 'sc_time_stamp.cpp') 'double sc_time_stamp() { return 0.0; }' -Encoding ascii
  $cpp=@(Get-ChildItem $dir -Filter '*.cpp' | ForEach-Object {'"'+$_.FullName+'"'})
  $inc=Join-Path $runtime 'include'
  $exe=Join-Path $dir ($top+'.exe')
  $command='call "'+$vsdev+'" -arch=amd64 && cl /nologo /std:c++20 /EHsc /I"'+$dir+'" /I"'+$inc+'" /I"'+(Join-Path $inc 'vltstd')+'" '+($cpp -join ' ')+' "'+(Join-Path $inc 'verilated.cpp')+'" "'+(Join-Path $inc 'verilated_timing.cpp')+'" "'+(Join-Path $inc 'verilated_threads.cpp')+'" /Fe:"'+$exe+'" /link /SUBSYSTEM:CONSOLE'
  Push-Location $dir
  try { & $env:ComSpec /d /c $command | Out-Host; if($LASTEXITCODE -ne 0){throw "C++ build failed: $top"} }
  finally { Pop-Location }
  return $exe
}
$model=Join-Path $PSScriptRoot 'gowin_hyperram_read_model.v'
$adapter=Join-Path $snapshot 'NES4KLiteXHyperRAM.v'
$lane=Build-Test 'gowin_hyperram_lanes_tb' @((Join-Path $PSScriptRoot 'gowin_hyperram_lanes_tb.sv'),$model,$adapter)
$files=@((Join-Path $PSScriptRoot 'gowin_cpu_hyperram_tb.sv'),$model,$adapter,
 (Join-Path $snapshot 'NES4KMemoryController.v'),(Join-Path $snapshot 'nes.v'),
 (Join-Path $project 'NES/fpganes_4k/tests/gowin_sp_2k_test_model.v'))
foreach($name in @('NESClockGen.v','compat.v','cpu.v','ppu.v','apu.v','mmu.v','MicroCode.v','rs232c_tx_rx.v')){
  $files+=Join-Path $src $name
}
$cpu=Build-Test 'gowin_cpu_hyperram_tb' $files
foreach($latency in @(0,5,20,60)){
  Write-Host "Read latency $latency"
  & $lane "+latency=$latency"; if($LASTEXITCODE -ne 0){throw 'Lane test failed'}
  & $cpu "+latency=$latency"; if($LASTEXITCODE -ne 0){throw 'CPU test failed'}
}
if($MarioRom){
  $bytes=[IO.File]::ReadAllBytes((Resolve-Path $MarioRom).Path)
  if($bytes.Length -lt 32784 -or $bytes[0] -ne 0x4e -or $bytes[1] -ne 0x45 -or $bytes[2] -ne 0x53 -or $bytes[3] -ne 0x1a -or $bytes[4] -ne 2 -or ($bytes[6] -band 4)){
    throw 'Expected a 32 KiB iNES PRG without trainer'
  }
  $hex=Join-Path $out 'mario_prg.hex'
  $lines=for($i=16;$i -lt 32784;$i+=4){[BitConverter]::ToUInt32($bytes,$i).ToString('x8')}
  Set-Content $hex $lines -Encoding ascii
  foreach($latency in @(0,5,20,60)){
    & $cpu "+latency=$latency" "+mario=$hex"; if($LASTEXITCODE -ne 0){throw 'Mario startup test failed'}
  }
}
Write-Host "All tests passed. Build: $out"

