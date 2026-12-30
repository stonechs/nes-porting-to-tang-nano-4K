$ErrorActionPreference = 'Stop'
$envScript = Join-Path $env:LOCALAPPDATA 'oss-cad-suite/environment.ps1'
if (!(Test-Path $envScript)) { throw "Missing OSS CAD Suite: $envScript" }
. $envScript
$project = Join-Path (Split-Path -Parent $PSScriptRoot) 'NES/fpganes_4k'
$rtl = Join-Path (Split-Path -Parent $project) 'fpganes/src/MicroCode.v'
$build = Join-Path (& "$project/../../tools/Get-NesBuildDirectory.ps1") 'sim/microcode_joint'
New-Item -ItemType Directory -Force $build | Out-Null
$sim = Join-Path $build 'microcode_joint_tb.vvp'
& iverilog -g2012 -s microcode_joint_tb -o $sim $rtl (Join-Path $PSScriptRoot 'microcode_joint_tb.sv')
if ($LASTEXITCODE) { throw 'Icarus compilation failed' }
Push-Location $PSScriptRoot
try {
  & vvp $sim
  if ($LASTEXITCODE) { throw 'Simulation failed' }
} finally { Pop-Location }
