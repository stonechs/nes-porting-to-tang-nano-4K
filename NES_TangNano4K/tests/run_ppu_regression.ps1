$ErrorActionPreference = 'Stop'

$tests = @(
    'run_ppu_unit_core_tb.ps1',
    'run_ppu_top_sprite_tb.ps1',
    'run_ppu_sprite_pipeline_tb.ps1',
    'run_ppu_sprite_window_probe_tb.ps1',
    'run_ppu_sprite_frame_count_tb.ps1'
)
$suiteTimer = [System.Diagnostics.Stopwatch]::StartNew()
$results = @()

foreach ($test in $tests) {
    $path = Join-Path $PSScriptRoot $test
    $timer = [System.Diagnostics.Stopwatch]::StartNew()
    Write-Host "=== $test ==="
    & powershell -NoProfile -ExecutionPolicy Bypass -File $path
    $exitCode = $LASTEXITCODE
    $timer.Stop()
    if ($exitCode -ne 0) {
        throw "$test failed with exit code $exitCode after $($timer.Elapsed.TotalSeconds.ToString('N1')) s"
    }
    $results += [pscustomobject]@{ Test = $test; Seconds = $timer.Elapsed.TotalSeconds }
    Write-Host ("PASS {0} ({1:N1} s)" -f $test, $timer.Elapsed.TotalSeconds)
}

$suiteTimer.Stop()
Write-Host ''
Write-Host 'PPU regression summary:'
$results | Format-Table -AutoSize
Write-Host ("ALL PPU TESTS PASSED ({0:N1} s total)" -f $suiteTimer.Elapsed.TotalSeconds)
