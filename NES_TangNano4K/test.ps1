$ErrorActionPreference = 'Stop'
$tests = @(
    'run_ppu_nametable_falling_edge_tb.ps1',
    'run_ppu_ppudata_stress_tb.ps1',
    'run_chr_write_window_tb.ps1',
    'run_hyperram_tb.ps1'
)
foreach ($test in $tests) {
    Write-Host "Running $test"
    & (Join-Path $PSScriptRoot "NES/fpganes_4k/tests/$test")
    if ($LASTEXITCODE -ne 0) { throw "$test failed ($LASTEXITCODE)" }
}
Write-Host 'V2 focused regressions passed.'
