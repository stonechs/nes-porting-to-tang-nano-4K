# Tang Nano 4K NES experiment: 150 MHz serializer clock and PPU /14.
# External board oscillator: 27 MHz.
create_clock -name clk27M -period 37.037 -waveform {0 18.518} [get_ports {clk27M}]

# HyperRAM PLL: 27 MHz * 50 / 9 = 150 MHz (Gowin PLLVR settings).
create_generated_clock -name clk_hyperram_ref -source [get_ports {clk27M}] -multiply_by 50 -divide_by 9 [get_pins {cpuclk/pllvr_inst/CLKOUT}]

# Display PLL supplies 126 MHz TMDS; CLKDIV /5 produces 25.2 MHz pixels.
create_generated_clock -name clk_display_x5 -source [get_ports {clk27M}] -multiply_by 14 -divide_by 3 [get_pins {memclk/pllvr_inst/CLKOUT}]
create_generated_clock -name clk_display_pixel -source [get_pins {memclk/pllvr_inst/CLKOUT}] -divide_by 5 [get_pins {u_div_5/clkdiv_inst/CLKOUT}]

# HyperRAM user clock is 75 MHz. The optional 37.5 MHz debug clock
# is optimized away in the release build when no debug logic uses it.
create_generated_clock -name clk_hyperram_user -source [get_pins {cpuclk/pllvr_inst/CLKOUT}] -divide_by 2 [get_nets {clk_dram}]

# PPU toggles every 7 user cycles, giving a divide-by-14 clock.
create_generated_clock -name clk_nes_ppu -source [get_nets {clk_dram}] -edges {13 27 41} [get_nets {nes_clock_gen/clk_nes}]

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

# CHR RAM now samples on the falling PPU edge. The USER1 bridge and
# PPU launch on rising edges; retain the half-cycle checks.
report_timing -setup -from_clock [get_clocks {clk_nes_ppu}] -to [get_pins {memory/chr_mem_*_s/DI[*]}] -max_paths 20 -max_common_paths 1
report_timing -hold -from_clock [get_clocks {clk_nes_ppu}] -to [get_pins {memory/chr_mem_*_s/DI[*]}] -max_paths 20 -max_common_paths 1

# CPU work RAM samples on the falling PPU edge, like the nametable.
create_generated_clock -name clk_nes_cpuram -source [get_nets {nes_clock_gen/clk_nes}] -divide_by 1 [get_pins {memory/cpuram/sp_inst_0/CLK}]
report_timing -setup -from_clock [get_clocks {clk_nes_ppu}] -to_clock [get_clocks {clk_nes_cpuram}] -max_paths 10 -max_common_paths 1
report_timing -setup -from_clock [get_clocks {clk_nes_cpuram}] -to_clock [get_clocks {clk_nes_ppu}] -max_paths 10 -max_common_paths 1

# Emit global worst paths so remaining cross-domain checks are visible.
report_timing -setup -max_paths 50 -max_common_paths 1
report_timing -hold -max_paths 50 -max_common_paths 1

# Focused reports for the HyperRAM PHY. These commands add no timing exceptions.
report_timing -setup -from_clock [get_clocks {clk_hyperram_ref}] -to_clock [get_clocks {clk_hyperram_ref}] -max_paths 20 -max_common_paths 1

# Inspect the PPU-clocked USER1 bridge separately.
report_timing -setup -from_clock [get_clocks {clk_nes_ppu}] -to [get_pins {jtag_rom_bridge/*/D}] -max_paths 20 -max_common_paths 1
report_timing -setup -from [get_pins {jtag_rom_bridge/*/Q}] -to_clock [get_clocks {clk_nes_ppu}] -max_paths 20 -max_common_paths 1

# Four-channel shared APU datapath at 75/7 MHz. Reports only.
report_timing -setup -to [get_pins {nes/gen_apu.apu/sequenced.channels/*/D}] -max_paths 16 -max_common_paths 1
report_timing -hold -to [get_pins {nes/gen_apu.apu/sequenced.channels/*/D}] -max_paths 16 -max_common_paths 1
report_timing -setup -from [get_pins {nes/gen_apu.apu/sequenced.channels/*/Q}] -max_paths 16 -max_common_paths 1
report_timing -hold -from [get_pins {nes/gen_apu.apu/sequenced.channels/*/Q}] -max_paths 16 -max_common_paths 1

# Offset /7 clock. First rise at user edge 3, fall at 7, next rise at 10.
create_generated_clock -name clk_oam_tnd -source [get_nets {clk_dram}] -edges {5 13 19} [get_pins {nes_clock_gen/ram_clk_s0/Q}]
# The shared SDPB is enabled only at divider counts 6 and 2, i.e.
# 0,3,7,10 in a 14-tick dot. Its DO changes at least three ticks apart.
# RAM data/address launches are from the dot and slot clocks, the held
# RAM output, or oam_slot (at 0.5/7.5, >=2.5 ticks to the lookup).
# Keep divider-to-CEA/CEB single cycle. Only oam_slot has a late
# falling-edge launch to CEA. It changes half a tick after 0/7.
set_multicycle_path -setup -end -from [get_clocks {clk_hyperram_user}] -to [get_pins {nes/shared.storage/ram/DI[*] nes/shared.storage/ram/ADA[*] nes/shared.storage/ram/ADB[*]}] 3
set_multicycle_path -hold -end -from [get_clocks {clk_hyperram_user}] -to [get_pins {nes/shared.storage/ram/DI[*] nes/shared.storage/ram/ADA[*] nes/shared.storage/ram/ADB[*]}] 2
set_multicycle_path -setup -end -from [get_clocks {clk_nes_ppu}] -to [get_pins {nes/shared.storage/ram/DI[*] nes/shared.storage/ram/ADA[*] nes/shared.storage/ram/ADB[*]}] 3
set_multicycle_path -hold -end -from [get_clocks {clk_nes_ppu}] -to [get_pins {nes/shared.storage/ram/DI[*] nes/shared.storage/ram/ADA[*] nes/shared.storage/ram/ADB[*]}] 2
set_multicycle_path -setup -end -from [get_clocks {clk_oam_tnd}] -to [get_pins {nes/shared.storage/ram/DI[*] nes/shared.storage/ram/ADA[*] nes/shared.storage/ram/ADB[*]}] 3
set_multicycle_path -hold -end -from [get_clocks {clk_oam_tnd}] -to [get_pins {nes/shared.storage/ram/DI[*] nes/shared.storage/ram/ADA[*] nes/shared.storage/ram/ADB[*]}] 2
set_multicycle_path -setup -end -from [get_pins {nes_clock_gen/oam_slot_s0/Q}] -to [get_pins {nes/shared.storage/ram/CEA}] 3
set_multicycle_path -hold -end -from [get_pins {nes_clock_gen/oam_slot_s0/Q}] -to [get_pins {nes/shared.storage/ram/CEA}] 2
# APU samples DO on ticks 3/10 from 0/7. PPU consumes the other
# direction on ticks 7/14 from 3/10. Count only source (75 MHz) ticks.
set_multicycle_path -setup -start -from [get_pins {nes/shared.storage/ram/DO[*]}] -to [get_clocks {clk_oam_tnd}] 3
set_multicycle_path -hold -start -from [get_pins {nes/shared.storage/ram/DO[*]}] -to [get_clocks {clk_oam_tnd}] 2
set_multicycle_path -setup -start -from [get_pins {nes/shared.storage/ram/DO[*]}] -to [get_clocks {clk_nes_ppu}] 3
set_multicycle_path -hold -start -from [get_pins {nes/shared.storage/ram/DO[*]}] -to [get_clocks {clk_nes_ppu}] 2
report_timing -setup -to [get_pins {nes/shared.storage/ram/ADA[*]}] -max_paths 16 -max_common_paths 1
report_timing -hold -to [get_pins {nes/shared.storage/ram/ADA[*]}] -max_paths 16 -max_common_paths 1
report_timing -setup -to [get_pins {nes/shared.storage/ram/CEA}] -max_paths 16 -max_common_paths 1
report_timing -hold -to [get_pins {nes/shared.storage/ram/CEA}] -max_paths 16 -max_common_paths 1
report_timing -setup -to [get_pins {nes/shared.storage/ram/CEB}] -max_paths 16 -max_common_paths 1
report_timing -hold -to [get_pins {nes/shared.storage/ram/CEB}] -max_paths 16 -max_common_paths 1
report_timing -setup -from_clock [get_clocks {clk_hyperram_user}] -to_clock [get_clocks {clk_hyperram_user}] -max_paths 32 -max_common_paths 1
report_timing -setup -to [get_pins {nes/shared.storage/ram/ADB[*]}] -max_paths 12 -max_common_paths 1
report_timing -hold -to [get_pins {nes/shared.storage/ram/ADB[*]}] -max_paths 12 -max_common_paths 1
report_timing -setup -to [get_pins {nes/shared.storage/ram/DI[*]}] -max_paths 12 -max_common_paths 1
report_timing -hold -to [get_pins {nes/shared.storage/ram/DI[*]}] -max_paths 12 -max_common_paths 1
report_timing -setup -from [get_pins {nes/shared.storage/ram/DO[*]}] -max_paths 12 -max_common_paths 1
report_timing -hold -from [get_pins {nes/shared.storage/ram/DO[*]}] -max_paths 12 -max_common_paths 1

# Separate the dot-domain address cone from the registered slot selection.
report_timing -setup -from_clock [get_clocks {clk_nes_ppu}] -to_clock [get_clocks {clk_oam_tnd}] -max_paths 12 -max_common_paths 1
report_timing -hold -from_clock [get_clocks {clk_nes_ppu}] -to_clock [get_clocks {clk_oam_tnd}] -max_paths 12 -max_common_paths 1
report_timing -setup -to [get_pins {nes_clock_gen/oam_slot_s0/D}] -max_paths 2
report_timing -hold -to [get_pins {nes_clock_gen/oam_slot_s0/D}] -max_paths 2

# Primary OAM and palette. Report the shared ports without relaxing timing.
report_timing -setup -to [get_pins {nes/ppu/packed_ram.storage/ram/ADB[*]}] -max_paths 12 -max_common_paths 1
report_timing -hold -to [get_pins {nes/ppu/packed_ram.storage/ram/ADB[*]}] -max_paths 12 -max_common_paths 1
report_timing -setup -to [get_pins {nes/ppu/packed_ram.storage/ram/ADA[*]}] -max_paths 12 -max_common_paths 1
report_timing -hold -to [get_pins {nes/ppu/packed_ram.storage/ram/ADA[*]}] -max_paths 12 -max_common_paths 1
report_timing -setup -to [get_pins {nes/ppu/packed_ram.storage/ram/DI[*]}] -max_paths 12 -max_common_paths 1
report_timing -hold -to [get_pins {nes/ppu/packed_ram.storage/ram/DI[*]}] -max_paths 12 -max_common_paths 1
report_timing -setup -from [get_pins {nes/ppu/packed_ram.storage/ram/DO[*]}] -max_paths 12 -max_common_paths 1
report_timing -hold -from [get_pins {nes/ppu/packed_ram.storage/ram/DO[*]}] -max_paths 12 -max_common_paths 1
report_timing -setup -to [get_pins {nes/ppu/packed_ram.storage/ram/CEA}] -max_paths 12 -max_common_paths 1
report_timing -hold -to [get_pins {nes/ppu/packed_ram.storage/ram/CEA}] -max_paths 12 -max_common_paths 1
# Separate PPU and DMA register launches from the HyperRAM cross-domain path.
report_timing -setup -from_clock [get_clocks {clk_nes_ppu}] -to [get_pins {nes/ppu/packed_ram.storage/ram/DI[*]}] -max_paths 12 -max_common_paths 1
report_timing -setup -from [get_pins {nes/ppu/packed_ram.storage/ram/DO[*]}] -to [get_pins {simple2x/*/DI[*]}] -max_paths 12 -max_common_paths 1
report_timing -setup -from [get_pins {nes/ppu/packed_ram.storage/oam_dout*/Q}] -to_clock [get_clocks {clk_nes_ppu}] -max_paths 12 -max_common_paths 1
# Verify all related-clock paths through the shared channel pipeline,
# including the CPU decode slot. Do not relax the clock relationships.
report_timing -setup -from_clock [get_clocks {clk_nes_ppu}] -to_clock [get_clocks {clk_oam_tnd}] -max_paths 12 -max_common_paths 1
report_timing -hold -from_clock [get_clocks {clk_nes_ppu}] -to_clock [get_clocks {clk_oam_tnd}] -max_paths 12 -max_common_paths 1
report_timing -setup -from_clock [get_clocks {clk_oam_tnd}] -to_clock [get_clocks {clk_nes_ppu}] -max_paths 12 -max_common_paths 1
report_timing -hold -from_clock [get_clocks {clk_oam_tnd}] -to_clock [get_clocks {clk_nes_ppu}] -max_paths 12 -max_common_paths 1
