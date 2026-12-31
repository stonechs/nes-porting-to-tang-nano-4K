$ErrorActionPreference = 'Stop'
$tests = @(
    'run_hdmi_ecp5_tb.ps1',
    'run_nes_clock_gen_tb.ps1',
    'run_ppu_sprite_pipeline_tb.ps1',
    'run_ppu_oam_palette_tb.ps1',
    'run_apu_rom_tb.ps1',
    'run_apu_slots_tb.ps1',
    'run_compact_hyperram_tb.ps1',
    'run_apu_dmc_trim_tb.ps1',
    'run_apu_timer_regression_tb.ps1',
    'run_simple2x_scaler_tb.ps1',
    'run_frame_reanchor_end_to_end_tb.ps1',
    'run_ppu_sprite0_reanchor_tb.ps1',
    'run_ppu_overflow_reanchor_tb.ps1',
    'run_chr_write_permission_tb.ps1',
    'run_nes4k_virtual_controller_tb.ps1',
    'run_user2_scan_tb.ps1',
    'run_nes4k_jtag_debug_trim_tb.ps1',
    'run_uart_trim_tb.ps1',
    'run_ppu_nametable_falling_edge_tb.ps1',
    'run_ppu_ppudata_stress_tb.ps1',
    'run_chr_write_window_tb.ps1',
    'run_microcode_joint_tb.ps1',
    'run_cpu_gowin_addsub_tb.ps1',
    'run_cpu_pc_equivalence_tb.ps1',
    'run_cpu_local_ppu_tb.ps1',
    'run_nrom_prg_start_tb.ps1',
    'run_litex_hyperram_bridge_tb.ps1',
    'run_gowin_hyperram_word_tb.ps1',
    'run_nrom_loader_word_tb.ps1',
    'run_litex_hyperram_word_tb.ps1',
    'run_jtag_passthrough_tb.ps1',
    'run_jtag_busy_guard_tb.ps1',
    'run_nes4k_jtag_prg_word_tb.ps1',
    'run_flash_tb.ps1'
)
Write-Host 'Running virtual controller Python unit tests'
& py -3 -B -m unittest discover -s (Join-Path $PSScriptRoot 'tests') -p 'test_virtual_controller.py'
if ($LASTEXITCODE -ne 0) { throw "Virtual controller Python tests failed ($LASTEXITCODE)" }
Write-Host 'Running flash image and loader Python unit tests'
& py -3 -B -m unittest discover -s (Join-Path $PSScriptRoot 'tools/tests')
if ($LASTEXITCODE -ne 0) { throw "Flash/loader Python unit tests failed ($LASTEXITCODE)" }
foreach ($test in $tests) {
    Write-Host "Running $test"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "tests/$test")
    if ($LASTEXITCODE -ne 0) { throw "$test failed ($LASTEXITCODE)" }
}
Write-Host 'Running NROM startup with shared OAM and palette'
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'tests/run_nrom_prg_start_tb.ps1') -SharedPPU
if ($LASTEXITCODE -ne 0) { throw "Shared PPU startup failed ($LASTEXITCODE)" }
Write-Host '4K focused regressions passed.'
