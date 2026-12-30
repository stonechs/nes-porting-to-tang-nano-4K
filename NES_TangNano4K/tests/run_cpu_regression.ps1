$ErrorActionPreference = 'Stop'

$tests = @(
    'run_nestest_cpu_tb.ps1',
    'run_cpu_stress_tb.ps1',
    'run_nes4k_hyperram_dma_integration_tb.ps1'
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
Write-Host 'CPU regression summary:'
$results | Format-Table -AutoSize
Write-Host ("ALL CPU TESTS PASSED ({0:N1} s total)" -f $suiteTimer.Elapsed.TotalSeconds)
