# Tang Nano 4K NES timing constraints for V1.0.115 150 MHz HyperRAM and PPU /14.
# External board oscillator: 27 MHz.
create_clock -name clk27M -period 37.037 -waveform {0 18.518} [get_ports {clk27M}]

# CPU/HyperRAM PLL: 27 MHz * 50 / 9 = 150 MHz (Gowin PLLVR settings).
create_generated_clock -name clk_hyperram_ref -source [get_ports {clk27M}] -multiply_by 50 -divide_by 9 [get_pins {cpuclk/pllvr_inst/CLKOUT}]

# Display PLL supplies the 135 MHz TMDS serialization clock (5 x 27 MHz).
create_generated_clock -name clk_display_x5 -source [get_ports {clk27M}] -multiply_by 5 [get_pins {memclk/pllvr_inst/CLKOUT}]

# HyperRAM IP divides its 150 MHz reference to a 75 MHz user clock.
create_generated_clock -name clk_hyperram_user -source [get_pins {cpuclk/pllvr_inst/CLKOUT}] -divide_by 2 [get_pins {memory/hyperram_i/u_hpram_top/clkdiv/CLKOUT}]

# Control and UART clock is bit 1 of a binary counter on the HyperRAM user clock.
create_generated_clock -name clk_system -source [get_pins {memory/hyperram_i/u_hpram_top/clkdiv/CLKOUT}] -edges {3 7 11} [get_nets {core_divider[1]}]

# NES PPU toggles every seven HyperRAM user clocks: fixed divide-by-14.
# Its rising edges are 14 user-clock periods apart; CPU advances every third.
create_generated_clock -name clk_nes_ppu -source [get_pins {memory/hyperram_i/u_hpram_top/clkdiv/CLKOUT}] -edges {15 29 43} [get_nets {nes_clock_gen/clk_nes}]

# Do not use an asynchronous clock group here. Gowin also cuts the derived
# PPU/nametable paths when the parent user clock is placed in such a group.
# The HyperRAM IP and display crossings require separate CDC review.



# Nametable SP samples on the falling PPU edge. Model its half-cycle path.
create_generated_clock -name clk_nes_nametable -source [get_nets {nes_clock_gen/clk_nes}] -divide_by 1 [get_pins {memory/ppuram/sp_inst_0/CLK}]

# Inspect both half-cycle directions at the single-port nametable RAM.
report_timing -setup -from_clock [get_clocks {clk_nes_ppu}] -to_clock [get_clocks {clk_nes_nametable}] -max_paths 10 -max_common_paths 1
report_timing -hold -from_clock [get_clocks {clk_nes_ppu}] -to_clock [get_clocks {clk_nes_nametable}] -max_paths 10 -max_common_paths 1
report_timing -setup -from_clock [get_clocks {clk_nes_nametable}] -to_clock [get_clocks {clk_nes_ppu}] -max_paths 10 -max_common_paths 1
report_timing -hold -from_clock [get_clocks {clk_nes_nametable}] -to_clock [get_clocks {clk_nes_ppu}] -max_paths 10 -max_common_paths 1

# CHR PPUDATA writes are recognized on one clk_system edge, delayed for one
# additional edge, and committed on the third sampled edge. The PPU holds its
# address/data window for the full PPU cycle; constrain only PPU-launched data
# paths to the shared CHR BSRAM data pins. Keep all other CDC paths timed.
set_multicycle_path -setup -from [get_clocks {clk_nes_ppu}] -to [get_pins {memory/chr_mem_chr_mem_0_*/DI[*]}] 3
set_multicycle_path -hold -from [get_clocks {clk_nes_ppu}] -to [get_pins {memory/chr_mem_chr_mem_0_*/DI[*]}] 2

# This PPU-to-CPURAM DI arc is active only in the read-data mux; actual CPURAM
# writes require the independent cpu_local and cart_cpu_we write enables.
# Keep the exception on this pin group only; do not cut other CDC paths.
set_false_path -from [get_clocks {clk_nes_ppu}] -to [get_pins {memory/cpuram/sp_inst_0/DI[*]}]

# Emit global worst paths so remaining cross-domain checks are visible.
report_timing -setup -max_paths 50 -max_common_paths 1
report_timing -hold -max_paths 50 -max_common_paths 1
