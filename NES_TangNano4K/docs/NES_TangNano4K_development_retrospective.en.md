# Porting the NES from the Tang Nano 9K to the 4K

**How we got video, audio and a working controller into 2,815 logic units**

**English** · [简体中文](NES_TangNano4K_development_retrospective.md) · [Board recordings][gallery] · [V3.1.40 release][release40]

*The original retrospective was written on December 29, 2026. It covers development through V3.1.40 (`61006f4`). The final section also explains where that design landed on the main branch.*

We started with a question. **Could an FPGA with just 4,608 logic units run an NES with a picture, sound and a controller?**

[hi631’s open-source Tang Nano 9K port][upstream] already had a CPU, a picture processing unit (PPU), an audio processing unit (APU), a memory controller and an audiovisual output path. We expected to change the target device, reassign the pins and clocks, and adapt the memory interface.

Then we put the two device reports side by side. The 4K had about half as much logic. The number of on-chip RAM blocks dropped from 26 to 10. It also used HyperRAM in place of dual-channel PSRAM. The resources the 9K design was *already using* exceeded the entire capacity of the 4K.

To get a picture first, we cut audio and used DVI. Once games ran, we wanted the four sound channels and HDMI audio back. By the time we got there, we had redesigned the HyperRAM transceiver, the 6502 microcode tables and even the sweep arithmetic in the two pulse channels. Practically every part of the console had a role in making it fit.

## 1. What had to change for the 4K?

The 9K project uses Ludvig Strigeus’s fpganes core. The 6502 fetches instructions from the cartridge. The PPU fetches graphics while scanning the screen. Sprite DMA takes over the CPU bus for short stretches. Before replacing the memory system, we needed to know when each of those clients expected its data and what a late response would cost.

### How far over budget were we?

We rebuilt upstream commit `6fa1017` with the same Gowin tool version we used for the 4K. The 9K still had 15 unused BSRAM blocks. The eleven it *used* already exceeded the 4K’s capacity by one. Placement looked even harder. The 9K occupied 4,159 configurable logic sections (CLS). The 4K has just 2,304.

| Post-route resource | Upstream 9K rebuild, GW1NR-9C | V3.1.40 on 4K, GW1NSR-4C |
|---|---:|---:|
| Logic | **7,605 / 8,640 (88.0%)** | **2,815 / 4,608 (61.1%)** |
| LUT / ALU | 6,847 / 494 | 2,704 / 111 |
| Distributed RAM (RAM16) | 44 | 0 |
| FF in logic + I/O | 3,958 + 5 | 1,672 + 0 |
| Occupied CLS | 4,159 / 4,320 (96.3%) | 1,964 / 2,304 (85.2%) |
| BSRAM | 11 / 26 | 9 / 10 |
| MULT9X9 multiplier primitives | 1 | 0 |
| IOLOGIC | 45 / 97 | 27 / 53 |

There’s a trap in the 9K arithmetic. Adding 6,847 LUTs and 494 ALUs gives 7,341. Gowin counts each of the 44 RAM16 instances as six more logic units, which accounts for the missing 264. The 4K design uses none. Subtracting the 4K’s capacity from the 9K’s usage gave us an initial shortfall of **2,997 logic units, 1,855 CLS and one BSRAM block**. This was a sizing estimate. Mapping changes when the device changes.

Where could we save 2,997 logic units? The largest numbers in the synthesis hierarchy were outside the 6502.

| Synthesis hierarchy, including children | 9K LUT / FF | 4K LUT / FF | What changed |
|---|---:|---:|---|
| Memory subsystem `memory` | 1,232 / 875 | 251 / 96 | Custom HyperRAM PHY and single-word controller replaced dual-channel PSRAM. CHR moved on chip. |
| HDMI transmitter | 957 / 604 | 424 / 297 | Replaced the transmitter and simplified it for the actual color range and packet schedule. |
| Cartridge mapping `multi_mapper` | 537 / 704 | 8 / 1 | NROM only. Fixed mapping eliminated bank-switching state. |
| APU | 616 / 350 | 312 / 362 | Removed DMC, time-shared the arithmetic across four voices and moved some lookups into shared RAM. |
| PPU | 665 / 400 | 631 / 407 | Kept eight sprite slots. Some storage moved outside this hierarchy. |
| 6502 including microcode | 470 / 95 | 447 / 117 | Reworked control decoding and read some opcode flags from shared RAM. |

The CPU and PPU together saved 57 LUTs in these two synthesis reports. Memory alone saved 981. The upstream SD controller and USB gamepad used another 447 and 445 LUTs respectively. Our JTAG loader and ROM bridge used 238 LUTs together, and the keyboard shared the interface. Module boundaries changed along the way, so summing the rows won’t give the post-route saving.

The 9K spent two RAM blocks each on the CPU, APU and memory subsystem, one each on the PPU and mapper, and three on video scaling. That makes eleven. The upstream instance was called `Hq2x`, but `SW[5]` was tied high on `disable_hq2x`. Color blending was already off. The three buffers were still there. Our Simple2x fit two scanlines into one block, saving two, while moving 8 KiB of CHR on chip cost four.

**Some savings came from redesign, others from changing the feature set.** Narrowing mapper support, dropping DMC and replacing peripherals all affected the comparison. The **38.0%** reduction later in this article compares two 4K designs with four-channel audio, V3.1.19 and V3.1.40.

> **How we measured the 9K.** On December 29, 2026 we rebuilt [the upstream project][upstream] with Gowin EDA V1.9.11.03 Education, top level `NES_TN9`. Synthesis passed. At placement, the LVCMOS33 constraints on two buttons conflicted with the tool’s 1.8 V setting for Bank 3 (CT1136). In a separate copy we changed only `BTN[0]` and `BTN[1]` to LVCMOS18. The synthesis netlist had the same SHA-256 before and after. Upstream had no SDC. Reported in-domain Fmax was 13.684 MHz for the 21.6 MHz system clock, 60.058 MHz for the 86.4 MHz divided memory clock and 47.766 MHz for the 25.2 MHz pixel clock. This was a resource measurement. We did not verify the electrical connections, program the 9K or sign off timing.

### Which accesses can wait?

On the GW1NSR-4C we could have routed all cartridge accesses through the new HyperRAM controller. A delay of a few cycles has very different consequences for the two processors, though.

For an instruction fetch, the CPU can hold the address until the data arrives. When the PPU fetches a tile, the display has already set the deadline for the next group of pixels. If graphics requests queued behind a CPU cache miss, the current scanline could suffer. We split the paths accordingly.

| Access | Storage | Reason |
|---|---|---|
| CPU program reads at `$8000–$FFFF` | HyperRAM with a one-word, aligned 32-bit cache | The bottom two address bits select a byte. Sequential fetches stay local until a word boundary. A jump outside that word also misses. |
| CPU reads and writes at `$0000–$07FF` | 2 KiB of on-chip work RAM, mirrored through `$1FFF` | The stack, variables and scratch buffers belong to the console and are needed with every cartridge. |
| PPU pattern and nametable fetches | 8 KiB of CHR and 2 KiB of nametable RAM on chip | Nametable RAM accepts an address on the falling PPU edge. The PPU captures data on the rising edge. |
| HDMI scanout | Two on-chip scanlines | The display reads at its own pixel rate while the PPU writes a line. |

This also cleared up a question that kept coming back in timing reviews. We had once used local RAM to hold test code. The `CPURAM` that kept showing up in reports was the console’s 2 KiB of work RAM. It stayed when all game code moved into HyperRAM. It stayed when we took the 6502 microcode ROM out of block RAM, too.

The [V2 integration record][v2] contains two results that are easy to mix up. The archived V2 bitstream displayed Mario, Pig and Balloon on the board. A rebuild after integration used 4,401 logic units and nine BSRAM blocks. The files had different SHA-256 values, so the board result belonged to the archived file. We had a DVI picture at that point. Sound was still a long way off.

### Changing games by changing one file

Debugging a black screen meant loading ROMs over and over. Our first loader expected a binary image with everything laid out in advance. Later the [PC script][loader] accepted iNES directly. Our copy of Mario was 40,976 bytes, comprising a 16-byte header, 32 KiB of PRG and 8 KiB of CHR. The script mirrored PRG to fill the 64 KiB window, appended CHR and added the configuration and validity marker.

```text
0x00000–0x0FFFF    65,536 bytes    PRG loading window
0x10000–0x11FFF     8,192 bytes    CHR
0x12000–0x12007         8 bytes    Configuration and validity marker
Total              73,736 bytes    18,434 words of 32 bits each
```

Those are byte addresses in the loader. The 6502 and PPU each keep their own address space. The game still has 32 KiB of program content, and the PPU has no direct write path into CPU work RAM.

The [virtual gamepad][pad] uses the same USB cable. It sends the full eight-bit state when a key changes and sends an all-released state when the window loses focus. Pressing Enter changes the Start bit in the FPGA. The game decides when to latch the state and shift the bits out. That same interface later let us run three games headlessly.

## 2. V1 to V3.1 — A stray tile, a rolling picture and a frozen Mario title screen

### What was sticking out of the ground in Pig?

A strip of solid red ground runs along the bottom of the Pig title screen. Sometimes a blue square appeared at the very bottom. Sometimes we could make out a pattern. Zoomed in, it looked like the top half of a sprite’s head.

| V1.0.59 board capture. Look at the lower left. | The same area during another play session |
|---|---|
| ![A blue square in the red ground near the bottom left of the Pig title screen](images/retrospective/pig-v1-0-59-blue-tile.png) | ![Close-up of a blue and pink pattern at the bottom edge of the red ground](images/retrospective/pig-lower-left-detail.png) |

*The red and green squares at the top left of the first image are diagnostic markers we added. The stray blue tile is at the other end of the screen.*

We suspected a misplaced sprite. In V1.0.61 we widened the probe to cover PPU scanlines 234–239 and dots 0–31 on each line. The blue square remained, yet **the pixel selector chose no sprite pixels there in 332 consecutive frames**. That pointed to the background path for this particular stationary square. The earlier, rapidly flashing pattern had been probed over a much smaller area. We couldn’t draw the same conclusion about it.

### Sometimes the tile changed. Sometimes only its color did.

Mario was running by V1.0.118, but some background tiles had the wrong colors. Moving both the nametables and CHR on chip solved the bandwidth problem. We still had poorly scheduled transfers between clock domains. If the address reached RAM late or the return data missed the PPU’s sampling edge, the PPU could pick up the wrong byte even with perfect data in RAM.

The [background pipeline][bg-fetch] shows how far one wrong byte travels. In each group of eight dots the PPU latches the tile number at phase 1, selects the palette at phase 3, takes the first pattern bitplane at phase 5 and loads both planes into shift registers at phase 7. If it latches the previous tile number, two perfectly good CHR reads produce the wrong picture. If only the attribute bits are wrong, the shape survives and the color changes. The next frame can fetch everything correctly again.

We took too much comfort in the clocks sharing a source. In V2, dividing 75 MHz by 4 gave an 18.75 MHz system clock. Dividing it by 14 gave a PPU clock of about 5.357 MHz. **One PPU dot spans exactly 3.5 system cycles.** Two successive dot addresses therefore arrive half a system cycle apart in phase. Counting three available cycles tells you very little until you identify the edges that accept the address and capture the result.

We scheduled each direction separately. The PPU updates its fetch state on a rising edge. The address travels to RAM in the first half-cycle. RAM samples it at the falling edge. Data travels back in the second half-cycle for capture at the next rising edge. Each leg gets a nominal 93.3 ns. We checked the two margins separately after routing.

- By the [V2 release][v2-ppu] the nametable worked this way. The half-cycle setup margins were +22.939 ns and +80.780 ns. A directed simulation checked 1,906 background tile fetches and 1,905 attribute fetches.
- During the [LiteX work][ppu-clock] we moved CHR reads and writes to the falling PPU edge too. USER1 command handling and the loader bridge used the rising edge. We removed the old three-cycle exception for CHR writes.

The records tell us which clock edges we changed. We don’t have a cycle trace of that early bad frame, so we can’t tell which byte went wrong on that occasion.

### Why the whole picture crept upward

On another run the Pig title ended up in the lower half of the screen, with the two-player menu and ground above it. Mario’s score was cut off at the top and a blue strip opened up below the brick floor. When even the stationary score moves, it’s time to compare the PPU scan position with the HDMI raster.

| Pig wrapped vertically | Mario shifted vertically in V1.0.111 |
|---|---|
| ![The two-player menu and ground appear above the title. The red border marks the capture area.](images/retrospective/pig-frame-wrap.png) | ![The score is clipped at the top and a blue strip appears below the bricks](images/retrospective/mario-v1-0-111-frame-offset.png) |

A screenshot shows the offset. Measuring the drift took a sequence. In a separate V1.0.50 board test we had only a blue screen, but the probe could tell us the HDMI coordinates each time a PPU frame began. Over 1,800 frames in 30 seconds, the reading moved from line 21, pixel 75 to line 26, pixel 607. **The PPU frame origin had drifted by five lines and 532 pixels in half a minute.**

Two line buffers let HDMI read the previous line while the PPU writes the next one. Any persistent frame-rate error eventually exhausts that margin. We kept HDMI scanning continuously and sent the PPU one synchronization event per frame to restart it at pre-render. This stopped the drift from accumulating. It also gave us a new obligation. If we ended a frame early, all the end-of-frame housekeeping still had to happen.

### Why the last two columns were always wrong

When a piece of the background reappeared at the right edge, nametable wraparound seemed plausible. Feeding the scaler a line of column numbers from 0 to 255 gave us a simpler question. **Where did source column 0 actually land in the line buffer?**

The old Simple2x write pointer started at −2. With only the low eight bits used for addressing, −2 and −1 became 254 and 255. In V2.0.2 we started at 0, accepted writes for columns 0–255 and stopped at 256. Simulation checked every write address and verified that read positions advanced monotonically. That test covered 720 output columns. Later, at 640×480, we expanded each pair of source pixels into five output pixels in the order `A A A B B`. Exactly 128 groups fill the line. The two scaler tests used different rasters.

### The title looked perfect. Why wouldn’t Mario start?

We pressed Start twice on the virtual controller. The cursor never moved. Following the game’s interrupt handler led to a loop waiting for the previous frame’s Sprite 0 hit flag to clear.

A normal frame passes through a point where the PPU clears its status bits. HDMI resynchronization could change the scan coordinates directly and skip that point. The previous hit then survived into the next frame.

| Event | On screen | What Mario’s interrupt handler could read |
|---|---|---|
| Sprite 0 overlaps an opaque background pixel | Normal composition | `$2002[6]` becomes 1 |
| HDMI sends the PPU back to pre-render early | A new frame has begun | Old logic could still return 1 |
| Code waits for the old hit to disappear | The title keeps refreshing | The polling loop never exits |

[Commit `0c0fc82`][hit] added external resynchronization to the clear condition in V3.0.6. The test created a real overlap, then tried both a natural frame end and an external restart. We also compared Mario startup with resynchronization enabled. The fix stayed in V3.1. Checking the three bits together exposed another omission. VBlank and Sprite 0 hit had cleared, but sprite overflow at `$2002[5]` had survived. [V3.1.2][flags] fixed that one.

A display can repeat a frame indefinitely as long as the line-buffer reader keeps running. To find out whether the game is making progress, we now ask which status bit the CPU is reading and which event is supposed to change it.

## 3. V3.0 — How could 75 MHz be too slow for one byte?

We tried OpenMBMC and then LiteX to make room for HDMI audio and the APU. LiteX put the PHY at 75 MHz and the user interface at 37.5 MHz. Before worrying about speed we had a more basic problem. How could we prove that a JTAG write to PRG had actually happened?

HyperRAM can retain data across FPGA reconfiguration. Load the same Mario image every time and read it back, and every new write could be lost while the test still reports a perfect match. We temporarily removed the NES, leaving a memory self-test and USER2. Each bitstream used a different random seed. We wrote and checked the pattern, then wrote and checked its bitwise complement. Stale data couldn’t pass both rounds.

In the [standalone board test][latency], setting both latency parameters to 7 passed. Setting both to 3 failed on the first word. Crossing the read and write settings told us much more.

| LiteX read setting | Write setting | Bursting | First board pass |
|---:|---:|---|---|
| 7 | 7 | On | Passed |
| 7 | 3 | On | First word mismatched |
| 3 | 7 | On | Passed |
| 3 | 3 | Off | First word mismatched |
| 7 | 7 | Off | Passed |

Disabling bursts alone didn’t rescue 3/3. For the full system we chose read 3, write 7, bursting off. We changed how long the controller waited. The HyperRAM configuration register stayed untouched throughout, so we couldn’t infer a minimum device read latency of 3 from this experiment.

### A correct response can still be late

Our [V3.0.0 access probe][probe] sampled one in eight external memory transactions initiated by the CPU, excluding DMA and internal RAM. Of 128 samples taken while Mario ran, **zero were ready at the first opportunity to complete the CPU cycle**. The minimum and maximum recorded ACK ages were both eight PPU periods, about 1.49 µs. The eight-bit counter of missed opportunities had saturated at 255. The exact total was lost.

The tempting calculation was that a CPU cycle took three PPU dots, about 560 ns, giving memory 42 cycles at 75 MHz. On this LiteX design, 75 MHz was the internal PHY clock. The user port ran at 37.5 MHz, and in the [V3.1.1 integration simulation][litex-bus] the CK pin toggled at just 18.75 MHz during transfers. The command, wait, data transfer and ACK return took longer than the CPU could afford.

| Time since a PRG cache miss issued a request | What the CPU and PPU do |
|---|---|
| 0 ns, phase 0 | Register the memory request. This edge also samples the NMI level. |
| About 373 ns, phase 2 | Check ACK for the first time. If data is late, `hyperram_wait` holds the CPU while the PPU keeps drawing. |
| About 933 ns, next phase 2 | The CPU tries again. The PPU has advanced another three dots. |

The actual budget from request to first completion was **373 ns**. In V3.1.1 we used an external page as the DMA source. Across 69 CPU and DMA transactions, ACK arrived about 880–907 ns after the request. Every word compared correctly. Every transaction missed the first check and completed at the second. This simulation was separate from the V3.0.0 board sampling above. Cache hits and internal RAM bypassed the slow path.

### The CPU can wait. The scanline keeps moving.

On the board, sprites flickered on the Pig title screen. Mario’s scrolling background sometimes shifted out of place. By the V3.1.2 regression we could enter World 1-1. In a full-frame capture it was easy to overlook two short black marks below the score.

| V3.1.2 board regression, full capture | Detail from a play session after reloading Mario |
|---|---|
| ![World 1-1 with a cloud below the score and a green pipe to the right](images/retrospective/mario-v3-1-2-capture.png) | ![The coin counter reads 02. Short black marks sit below and to either side of the coin.](images/retrospective/mario-v3-1-2-cloud.png) |

*These captures show different moments in the game. In the right-hand image, look just below the coin next to 02. The person playing supplied the detail a still image misses. Those black marks were part of a cloud that kept flickering in and out.*

It looked much like the earlier PPU fetch errors. The memory stalls suggested a different question. **Had the CPU finished its work for this frame by the time the PPU reached that line?**

The PPU asserts NMI at the start of vertical blanking. If the CPU is waiting for an instruction fetch, time passes between sampling the interrupt level and starting the handler. Reading the vector, fetching the handler’s instructions and looking up tables can all incur further stalls. Accumulate 100 extra CPU cycles and 56 µs have gone by. The PPU has drawn 300 dots, nearly a scanline. The divider hasn’t changed at all, yet the CPU executes fewer instructions per frame.

Two jobs are particularly sensitive to that loss of time. First, the game prepares sprite coordinates, tile numbers and other attributes in work RAM, then writes `$4014` to start a 256-byte transfer into object attribute memory (OAM). Late preparation means late DMA. When the PPU evaluates sprites for the next line, the new attributes may still be missing. Sprites can flicker even if DMA reads entirely from on-chip RAM, because the code that starts it still fetches instructions from PRG.

Second, Mario keeps the score stationary while the scene below scrolls. The game has to write `$2005` and `$2000` at the right scan position for the PPU to pick up the new scroll coordinates and nametable. A late handler or late writes can leave the old settings active for a few lines around the split. The PPU can fetch every byte correctly and still start drawing at the wrong location.

We measured the stalls and saw the sprite and scrolling problems. We never captured NMI, the `$4014` write, the scroll writes and the scan position together on a faulty frame. That limits how precisely we can explain any one flickering cloud. It also gave us an acceptance test for our own PHY. We would check every returned word **and count how many arrived in time for the first CPU check**.

## 4. V3.1.11–V3.1.19 — Three ways to get a black screen

After returning to Gowin’s HyperRAM IP we saw normal color bars until a game loaded, then black. Changing the ROM made no difference. Disabling the APU left the screen black, too. We later found that turning off the APU had introduced a separate fault.

### Removing buttons shrank an address bus to one bit

V3.1.10 displayed a picture. V3.1.11 dropped the onboard buttons and went black. The diff showed that two signal declarations had disappeared with the button logic. Gowin inferred one-bit implicit nets for `chr_linaddr` and `prg_din`. Their destinations expected 22 and eight bits respectively. The tool still produced a bitstream.

[V3.1.12][width] restored the explicit declarations, kept the buttons out and cleared both EX3670 warnings. When a build suddenly gets much smaller, we now read the width warnings before calculating the percentage saved.

### Turning off sound stopped sprite DMA

The [V3.1.16 probe][dma] read the same program counter, `$C099`, across multiple scanlines. `PPUCTRL=$90` and `PPUMASK=$00`. The CPU had initialized the machine and just written `$4014`. OAM DMA should have taken the bus, moved 256 bytes and handed it back.

DMA uses `odd_or_even` to determine which cycle starts the read/write sequence. That bit came from the APU’s internal timing logic. Compiling out the entire APU also removed the phase DMA was waiting for. We added a one-bit register to the audio-disabled build and toggled it on each `apu_ce`. The PC began moving again and `PPUMASK` reached `$1E`.

That bit explained the **audio-disabled diagnostic build**. With the APU back in place the screen could still go black, so we moved the probe earlier in startup.

### The CPU put `$FFFC` on the bus. Where was the memory request?

At `$C099` the CPU had at least reached sprite DMA. This time it never wrote the PPU register that enables rendering. We followed the failure back to the first operation after reset. **The CPU presented the reset-vector address, but the request logic missed the HyperRAM read.**

For Balloon, the 6502 should read `00 C0` from `$FFFC` and `$FFFD` and start at `$C000`. JTAG had read back all 18,434 32-bit words correctly while the CPU was held in reset. The loader issued those reads. When the CPU did its own fetching, one [board probe][ack] sampled `E7 E7`.

We first suspected that ACK was arriving before the data settled. V3.1.18 delayed ACK by one cycle. The screen stayed black. We moved the probe from the response to the request. In a separate capture at `$FFFC`, eight flags read back as `0xA0`.

| Decision | Probe values | What the old logic implied |
|---|---|---|
| Is the CPU reading program space? | Read 1, write 0, access allowed 1 | Permit the read |
| Can on-chip storage supply it? | Cache hit 0, local RAM 0 | Fetch from HyperRAM |
| Does the CPU have to yield the bus? | DMA read pending 0, CPU paused 0 | Register the request now |
| Final `external_cpu_request` | **0** | **The preceding values imply 1** |

**Why didn’t the CPU wait?** The [bus controller][nrom-bus] sets `hyperram_busy` only when it registers a request. Miss the request and `hyperram_busy` stays low, so `hyperram_wait` never asserts. The CPU can advance on the sampling edge, take stale bus data as its reset vector and jump to the wrong address. Delaying ACK can’t help a read the controller never received.

V3.1.19 [simplified the request condition][nrom-fix]. With NROM’s fixed mapping, the CPU address and read/write direction identify program reads at `$8000–$FFFF` directly. We retained the cache and DMA controls. In the [board tests after the change][nrom], both Balloon and Mario started and enabled rendering.

## 5. V3.1.19–V3.1.27 — What do you tackle with 65 logic units left?

With four voices restored, V3.1.19 used 4,543 of 4,608 logic units. Placement was tighter still. Of 2,304 CLS, 2,299 were occupied. **Five were free.** All ten BSRAM blocks were in use. Even adding a small probe register could move a substantial part of the circuit.

We started with the [adapter around Gowin’s IP][bridge]. In our NROM configuration only the loader writes external PRG. It already supplies a complete 32-bit word, so we could route that data straight through. We enabled all four bytes of the target word and kept the other three words masked. A 16-cycle command interval needs just a four-bit counter starting at 15. We also removed the extra ACK delay and registered the read word and ACK on the same edge. The controller still waited for both request withdrawal and burst completion before releasing the transaction.

Together the changes took the system from 4,543 to 4,497 logic units. Saving 46 logic units freed just two more CLS. We were running out of reasons to keep shaving bits off bridge counters.

### Why four HDMI samples needed a fifth slot

HDMI can send an audio sample packet once it has four stereo pairs. We had two banks of four slots, one filling while the other transmitted. Could we get by with four slots total? That depended on the last possible read of the old samples.

At a 25.2 MHz pixel clock, a new 48 kHz stereo pair arrives every 525 clocks. Each line lasts 800 clocks, with packet starts at 654, 686, 718 and 750. Just miss the final start and the next one is `800 + 654 − 750 = 704` clocks away. Allow one audio clock regeneration (ACR) packet to go first and then our own audio packet, each taking 32 clocks.

| Clocks since the previous group filled | Event | Can we overwrite the old samples? |
|---:|---|---|
| 525 | First pair of the new group arrives | No guarantee. Hold it in a spare slot. |
| By 768 | `704 + 32 + 32` clocks have elapsed. The old packet has finished reading. | All four original slots are available. |
| 1,050 | The second new pair arrives | Store both new pairs together, with 282 clocks to spare. |

Four slots were risky and eight were excessive. **Four plus one was enough.** In the [first pass][hdmi1] we also shifted the BCH check bits directly out of the registers that calculated them, dropping a position-based selector. In the [second pass][hdmi2] we looked at what could actually reach each TMDS encoder. Game colors supplied four high bits from RGB444 with four low zeros. The test pattern added `FF`. That made just 17 possible values on each eight-bit input. We kept all three encoders and specialized the conversion for those values.

Synthesis for `sample_tx` went from 587 to 454 to 407 LUTs. For the first pass we compared all three codewords before serialization on every cycle across 840,000 pixel clocks and 399 audio sample packets. Arbitrary RGB888 input would invalidate the 17-value assumption. A different raster would require us to calculate the 768-clock bound again.

### Sharing an arithmetic unit between two pulse channels

In [V3.1.22][sweep] our immediate goal was to share the variable shifter and sweep adder/subtractor between the two pulse channels. We calculated the first target after a rising edge and saved its 12-bit result on the falling edge. The second channel used the remaining half-cycle. Both targets were available together at the next rising edge. We eliminated one set of arithmetic without staggering the channel updates by a CPU cycle. V3.1.29 later extended this idea across a whole CPU period.

### Enough storage, too few ports

A scanline can display eight sprites. The evaluator keeps four bytes per selected sprite. Just 32 bytes of secondary OAM had cost us 256 flip-flops and a read multiplexer. Primary OAM occupied only a fraction of a RAM block. Why couldn’t we use the rest?

The CPU can write primary OAM on the very cycle that the evaluator writes a selected sprite to secondary OAM. One write port can’t accept both. In [V3.1.23][oam] we implemented a simplified mixer curve in logic, freeing a block for secondary OAM. In [V3.1.24][tnd] we put part of the mixer table back into unused addresses in that block and time-shared its read port. The two OAMs could still accept simultaneous writes.

The palette was a better partner for primary OAM. A CPU access can write primary OAM through `$2004` or the palette through `$2007`. It can’t select both. [V3.1.25][palette] moved 25 effective colors at six bits each, formerly 150 flip-flops, to physical byte addresses 256–287 in the primary OAM block. Both clients still needed reads on the same scanline. Who went first?

| 75 MHz ticks from a rising PPU edge | Shared primary OAM and palette read port |
|---:|---|
| 0 | Commit the previous CPU or DMA write |
| 3 | Present the primary OAM read address |
| 7 | Capture sprite data at the falling PPU edge |
| 10 | Present the current color address |
| 14 | Capture color at the rising PPU edge and write the pixel to the line buffer |

Each read had four ticks, about 53.33 ns, to reach its capture edge. The port selector also had to settle before the new address entered RAM. Candidate B used just 3,969 logic units but had only 0.293 ns of setup margin on that path. Candidate C used `syn_keep` to retain the mirrored-address decode. For eleven more logic units, margin rose to 4.814 ns and four more CLS became available. We kept C.

We faced similar choices twice more. In [V3.1.26][scale], sharing the HyperRAM return word and address saved 20 logic units but reduced free CLS from 110 to 89. In [V3.1.27][sprite] we loaded the full pattern in parallel only into sprite slot 7. The other slots passed the upper seven bits along their existing drawing shift paths and kept the load pulse for bit 0. Serializing X coordinates too saved five more LUTs but needed eight extra “X reached zero” flags and occupied twelve more CLS. We kept the pattern shift and left X alone.

## 6. V3.1.28 — Building a HyperRAM PHY from FPGA I/O primitives

We were down to 3,789 logic units. We went back to a single 6502 instruction fetch. How much data did the CPU actually want? Say it reads `$8002` and misses the cache. One word covering `$8000–$8003` is enough. A read at `$8003` hits the same word. Only when we reach `$8004` do we need another request.

The vendor IP was configured for x8 at 150 MHz with Burst16. Each transfer carried four 32-bit words. We kept one. The adapter had to identify its position, mask the other three beats on writes, then wait out the whole burst. We could strip every spare register out of the adapter and still have to finish that transfer on the pins.

Shortening it meant taking control of the clock pulses, the instant we released the bus and the way we recognized the first returning byte. We kept the request and acknowledgment interface seen by the CPU word cache, sprite DMA and JTAG host. We rewrote everything from there to the 13 HyperRAM pins.

The new module was [`NES4KCompactHyperRAM`][phy]. One part handles reset, configuration, the 48-bit command/address field and read/write timing. The other drives the I/O hardware directly, serializing and deserializing data, changing pin direction and sampling reads. That second part is our physical layer, or PHY.

The [4K top level][phy-top] enables `NES_4K_COMPACT_PHY` by default. The [memory controller][phy-select] then instantiates `compact_bridge`. The vendor files are still in the project because `NES_4K_VENDOR_PHY` lets us switch back for comparison. A directory listing alone is a poor guide to which hardware is active.

### Sending two bytes in four output slots

We kept the PLL at 150 MHz and divided by two with `CLKDIV` to make the 75 MHz user clock. We also lowered CK at the HyperRAM pins to 75 MHz during transfers. Each `OSER4` emits four successive values per user cycle. Line up the clock and data lanes and the reason for those four slots becomes clear.

| One CK period during a transfer | D0 | D1 | D2 | D3 |
|---|---:|---:|---:|---:|
| CK | 0 | 1 | 1 | 0 |
| CK# | 1 | 0 | 0 | 1 |
| Any one DQ output | A | A | B | B |

A and B are the bits on that lane from two consecutive bytes. Data changes every two slots. In this logical sequence, the two CK edges land in the middle of A and B. Eight lanes together send two bytes per clock. The 48-bit command/address field takes three clocks. Once the array write window opens, four bytes take two more clocks, with RWDS supplying the byte masks. Those two clocks cover only the payload. Command, latency and chip-select recovery take additional time.

| Pins | Transmit | Receive | Function |
|---|---|---|---|
| CK, CK#, CS# | 3 OSER4 | — | Generate the differential clock and chip select |
| DQ[7:0] | 8 OSER4 | 8 IDES4 | Eight IOBUFs switch between driving commands or write data and receiving read data |
| RWDS | 1 OSER4 | 1 IDES4 | One IOBUF switches between write mask and read strobe |
| RESET# | Ordinary output | — | Hold reset at power-up, then allow time for recovery |

### What if RWDS rises on the last sample?

For a read, the FPGA releases DQ after sending the command. The returning RWDS strobe tells us when to look for data. With the vendor’s automatic training gone, we used nine `IDES4` primitives to watch the eight DQ lines and RWDS together, taking four samples per CK.

The awkward case is a rising RWDS edge at the final sample of a group. We want data *after* the edge, and there’s no next sample left in that group. The [receiver][phy-rx] holds the previous group as `p0…p3` and the new group as `q0…q3`. If the edge lands at `p3`, we take `q0` and `q2` to assemble 16 bits. The first byte pair establishes the sampling position. The next group reuses it. Only two consecutive pairs can complete a 32-bit word.

One isolated RWDS transition must never let the CPU continue with half a word. If the second strobe is missing, the controller abandons that capture, retains the request and tries again. We saved much of the general-purpose interface’s control and buffering logic. We also took on responsibility for proving that the sampling window was reliable.

### Why we passed over the 3,094-Logic build

| Build in the comparison | Logic | FF | Occupied CLS | What authorizes the first access? |
|---|---:|---:|---:|---|
| V3.1.27 | 3,789 | 2,259 | 2,162 | Original Gowin IP |
| A | **3,094** | 1,570 | 1,984 | Assume a latency setting of 7 after reset |
| B | 3,166 | 1,571 | 1,998 | Write CR0 without reading it back |
| C, selected | 3,142 | 1,573 | **1,979** | Write CR0 and verify the latency and fixed-latency mode |

A was the smallest, but it assumed we knew the reset configuration. The LiteX read/write experiments were still fresh in our minds. C writes `0x8F0F` and checks bits 7 through 3 of CR0 before allowing PRG access. It cost 48 more logic units than A and occupied five fewer CLS. We still had to test writes to the array separately. A write ACK tells us that the controller finished sending the data.

For pin-level simulation we used Gowin’s primitive library and a digital memory model. We tried twelve discrete delays between 1.3 and 6.8 ns, missing RWDS, an incomplete strobe, incorrect CR0 readback and reset in mid-transaction. That exercises sampling and retry behavior. Measuring margin across temperature, voltage and sampling phase needs hardware.

On the board we held the CPU paused, filled 64 KiB with the complement of a random pattern, then wrote the original pattern. **Each pass read back 16,384 words with zero errors.** We finally had a repeatable answer to the question of stale data. One limitation remains. If valid RWDS never returns, the controller retries indefinitely. It has no timeout.

### How much did rewriting the interface save?

Both builds used the same 13 pin locations, I/O standards and pull settings. The CPU, PPU, four APU voices and HDMI stayed in place. The [build record][compact] gives two useful views. The synthesis hierarchy measures the circuit we replaced. The routed design tells us how much space we freed.

| V3.1.27 → V3.1.28 | Vendor IP and adapter | Custom single-word controller and PHY | Change |
|---|---:|---:|---:|
| Bridge and transceiver, synthesized LUT | 837 | 152 | −685 |
| Same hierarchy, synthesized ALU | 30 | 15 | −15 |
| Same hierarchy, synthesized FF | 778 | 92 | −686 |
| Whole design, routed Logic | 3,789 | 3,142 | −647 |
| Whole design, routed FF | 2,259 | 1,573 | −686 |
| Whole design, routed CLS | 2,162 | 1,979 | −183 |
| Whole design, IOLOGIC | 26 | 27 | +1 |
| Whole design, BSRAM | 10 | 10 | 0 |

Replacing `memory.gowin_bridge` with `memory.compact_bridge` reduced the interface hierarchy by **81.8% in LUTs and 88.2% in FFs**. Both figures include the controller and PHY. The report doesn’t isolate how much of the 685-LUT saving came from the PHY alone. IOLOGIC usage actually went up by one. The dedicated I/O hardware was still doing its job. Most of what disappeared was general-purpose logic and registers around it.

In V3.1.20, changing only the adapter around the vendor IP saved 46 logic units. In V3.1.28, rewriting all the way to the pins saved **647 logic units (17.1%)** in one release. That accounted for **37.4%** of the net reduction from V3.1.19 to V3.1.40. Later changes to startup counters and control logic brought `compact_bridge` to 161 LUTs and 93 FFs in V3.1.40. The 152-LUT figure belongs to the first replacement.

### A read takes 23 ticks. A CPU cycle takes 42. Why only five ticks to spare?

Count from the phase that issues the request. A PPU dot takes 14 user clocks. The CPU can advance every three dots. The request goes out in phase 0, and the first check arrives in phase 2.

```text
75 MHz tick       0             14          23    28             42
CPU phase         0              1                 2              0
                  Issue read                ACK   First check    Next cycle
                                            |--5--|
```

In the model, 23 ticks took about 307 ns. The first check came at tick 28, leaving about 67 ns. Subtracting from a whole CPU period would have counted an extra PPU dot that we never had.

The integration test loaded a short program through the USER1 bus. The CPU fetched its reset vector, ran the program and wrote `$81` to `$4014`. The testbench checked all 256 writes to `$2004` byte by byte. CPU and DMA together made 71 external accesses. Every one met the first check. The earlier 0/128 came from LiteX board samples. The 71/71 came from a digital model of the Compact design. They answer the same question under different conditions. They cannot establish a measured speedup on hardware.

## 7. V3.1.29 — One read port for instructions, sprites and sound

Our next 10% reduction meant getting down to 2,827 logic units. All four APU voices still updated in parallel, leaving much of the arithmetic idle for most of a CPU cycle. We had already shown that primary OAM and the palette could fit two reads into one PPU dot. A CPU period spans three dots. That gave us six read opportunities.

### Give sprites the three slots they can’t give up

The [SDPB block holding secondary OAM][slots] uses 16-bit word addresses. Sprites need one read every PPU dot. We reserved the first read for them and assigned the second by CPU phase.

| CPU phase | First read | Second read | Physical word addresses for the second read |
|---|---|---|---|
| 0 | Secondary OAM | 6502 opcode table B | 256–511 |
| 1 | Secondary OAM | Mixer table for both pulse channels | 96–126 |
| 2 | Secondary OAM | Triangle and noise mixer table | 0–75 |

Secondary OAM occupies 128–159. The other three tables are normally read-only. Each pulse volume ranges from 0 to 15, so their sum has 31 possible values. With DMC off, the other mixer index is `3 × Triangle + 2 × Noise`, with a maximum of 75. That accounts for the 31-entry and 76-entry tables. Restoring DMC would require a new capacity calculation.

The CPU was the part we worried about. We don’t know the table address until the opcode arrives. Could later decoding cause a spurious bus write? We checked all 256 opcodes. None writes to the bus in the first execution state after fetch. The 16 bits from table B latch at the end of phase 0, in time for phase 2. Three more bits are decoded locally. That was the evidence we needed to let a CPU table live in sprite RAM.

### All four voices still play together

Each voice retains its own length, timer and waveform state. At a CPU enable we capture the register write, previous enables and frame events. On user-clock ticks 3, 10, 17 and 24 we pass Pulse 1, Pulse 2, Triangle and Noise through one update circuit in turn. We then deliver the mixed result. The next-state calculations take turns. Every sample sent to HDMI still contains all four voices.

This introduced a subtle testing problem. Relative to the parallel design, the PCM stream shifted later by five PPU periods, about 0.933 µs. The audio comparison needed that offset. CPU status reads still had to match at the original read instant. Shifting every expected result by five periods would let a late status update pass unnoticed.

The comparison ran for 100,000 CPU enables and 106 half-frame events. We preserved the one-count difference between the two channels’ negative sweeps. The [V3.1.1 timer tests][timer] paid for themselves again. Period registers of 64 and 128 should produce steps 130 and 258 CPU cycles apart. Timer value 8 should play and 7 should mute. Noise period index 0 should shift every four cycles. You can hear sound without hearing a one-cycle error.

APU synthesis went from 546 to 313 LUTs and from 289 to 362 FFs. With the CPU decode and memory-control changes included, the full design saved **339 logic units**, added **99 FFs** and freed just **19 CLS**. We had met two successive area targets. All ten RAM blocks were still occupied.

## 8. V3.1.30–V3.1.34 — How much logic is one free RAM block worth?

A small change had nearly disappeared inside the previous release’s big saving. Shortening the USER1 word address from 16 to 15 bits and simplifying readback took the entire bridge from 104 to 103 LUTs. The present window fit, but a larger ROM window would need that bit back. One LUT wasn’t worth the restriction. [V3.1.30][lfsr] restored the 16-bit address and replaced the audio divider with a 10-bit LFSR. The design gained ten logic units, shed nine FFs and freed thirteen CLS.

The next choice was more expensive. The remaining dedicated ROM held 6502 microcode. Moving that table would leave a whole RAM block for the next feature that needed one.

### Finding 933 unreachable combinations among 2,048 addresses

The microcode address consists of an eight-bit opcode and a three-bit microstep. Table L selects a micro-operation, A expands its control fields and B supplies opcode-specific flags. An instruction doesn’t necessarily visit all eight microsteps. But a step that never occurred in Mario might occur in the next game. We needed a criterion independent of the ROM.

[V3.1.31][micro] started at reset, allowed all 256 opcodes at each fetch and retained possible successors for both branch outcomes, carry states and page crossings. The 933 addresses outside that conservative reachable set became don’t-cares for L+A. B depends only on the opcode and must be right for all 256 values. Its 16-bit table still uses the shared port from the previous section. The ROM we eliminated was specifically the dedicated microstep ROM.

Logic rose from 2,813 to 2,972, CLS from 1,947 to 2,005, and BSRAM fell from ten blocks to nine. **We spent 159 logic units and 58 CLS to free one whole BSRAM block.** That trade shipped in [V3.1.31][release].

[V3.1.32][cpu32] looked at the expanded 19-bit control output. Decoding each bit independently meant identifying the same micro-operation over and over. Deduplicating complete output words left only 41 distinct values. We detected the matching word first, then ORed the relevant matches for each output bit. CPU synthesis fell from 552 to 477 LUTs. The full design recovered 91 logic units, bringing the net cost of the free RAM block down to 68 logic units relative to V3.1.30.

### How did we remove 172 flip-flops without freeing a single CLS?

Each of the four voices now had 65 state bits, 260 in total. Secondary OAM still had unused RAM addresses. [V3.1.33][ff33] put the upper 32 bits of each voice there and kept the lower 33 rotating through registers. We also reused the USER1 shift register to hold read data on ACK. The target was a 10–15% reduction in whole-system FFs.

| Synthesis hierarchy | FF change | LUT change | What changed |
|---|---:|---:|---|
| Four APU voices | −141 | −76 | Moved 128 state bits, reused triangle fields, eliminated length staging and added initialization flags |
| Shared RAM | +1 | +144 | Widened the port to 32 bits. Existing tables still needed halfword selection, plus new read/write selection. |
| USER1/2 loader | −32 | +71 | Shared storage between shifting and read responses, adding input selection |
| JTAG ROM bridge | 0 | −69 | Synthesis mapped part of the readback selector into the loader |
| **These four hierarchies** | **−172** | **+70** | **Subtotal only** |

After routing, FF usage fell from 1,681 to 1,509, a 10.23% reduction. Logic went from 2,881 to 2,975. Occupied CLS stayed at 1,971. Even just the APU and shared RAM together cost 68 extra LUTs. Selecting what to read and write consumed the space we’d hoped to free.

V3.1.34 compressed each voice to 64 bits, split into a 32-bit control word and a 32-bit timing word. Both lived in the same RAM, using finer slots at 75 MHz. The system dropped to 1,401 FFs, while Logic rose to 3,050.

The board gave us a stronger reason to stop. With the same Mario image, V3.1.31 had sound, V3.1.33 had sound, and V3.1.34 went silent again. Both V3.1.34 trials failed that check. The two-word schedule and reset values warranted investigation, but the records never isolated one cause. We kept the [rollback record][status] and returned to the four sets of voice registers from V3.1.32.

## 9. V3.1.35–V3.1.40 — Multiple decode matches and one missing sampling stage

After returning to V3.1.32 we tried to shrink JTAG again. Back in [V3.1.9][jtag] we had removed the bridge’s 32-bit `wb_rdata` register. The host holds the address and write data while waiting for ACK, leaving the bridge to select the return value. The loader still needs to save the result at ACK because the address can change before the next JTAG Capture-DR.

V3.1.35 reduced USER1 input sampling from two stages to one and changed the state that starts a PRG request. It saved five FFs but added seventeen LUTs across the system. Four separate builds traced the additional LUTs to the PRG state change. V3.1.36 restored `PRG_START` and kept single-stage sampling for the moment. Those five flip-flops would eventually come back.

### Halving ALU usage, then undoing one of the changes

[V3.1.37](../report/alu_v3.1.37.md) updated the stack pointer in two nibbles, split the carry paths of several PPU and HDMI counters, and precomputed combinations of volume levels in shared RAM. Whole-system ALU usage dropped from 184 to 92. LUT usage rose by just three. The resulting 2,792 logic units are the lowest figure in the appendix.

For V3.1.38 we decided to undo the precomputed mixer indices while keeping the other arithmetic changes. We again calculated `Pulse1 + Pulse2` and `3 × Triangle + 2 × Noise` at runtime. Words 512–1,023 in the shared table no longer held volume combinations. This cost 48 logic units and thirteen CLS. We have no evidence linking the precomputed mixer to the earlier loss of sound. Those experiments belonged to different versions.

### Why can one JMP match three control words?

V3.1.32 required each valid address to match exactly one control word. [V3.1.39](../report/cpu_area_v3.1.39.md) asked what happens if the desired output is `v` and every set bit in another word `w` is already present in `v`. If both words match, which unintended bit turns on?

None. The condition is `(w & ~v) == 0`. The generator requires the target word to match, permits additional matches for subsets and forbids any match that would set an unwanted bit. It can then try removing inputs from each output OR, checking the entire reachable address set after every removal.

For the original retrospective we enumerated the decoder in `MicroCode.v` at `61006f4` again. Here are three actual results. The microstep is the internal `State` value. The hexadecimal words show only the expanded 19-bit L+A output.

| Opcode and microstep | Simultaneously matching control words | Final output |
|---|---|---|
| `$A9`, LDA immediate, state 1 | `u22 = 41004` | `41004` |
| `$8D`, STA absolute, state 2 | `u0 = 00184`, `u36 = 60184` | `60184` |
| `$4C`, JMP absolute, state 1 | `u1 = 04000`, `u2 = 04A84`, `u38 = 64A84` | `64A84` |

In the last row, `04000 | 04A84 | 64A84` still gives `64A84`. Of the 1,115 conservatively reachable addresses, **865 matched once, 209 twice and 41 three times**. Every final output agreed with the original L table and A expansion equations. We checked the 19 logical B outputs separately at all 2,048 addresses. These counts describe distinct addresses. A running game visits some of them far more often than others.

We still had 41 control words. Shared product terms dropped from 207 to 193, and total inputs to the 19 output ORs fell from 156 to 130. Together with Gowin’s native add/subtract carry chain, the design chosen from 32 whole-system candidates reduced microcode from 160 to 129 LUTs and the CPU from 473 to 447 LUTs. Another candidate used six fewer logic units overall but occupied 25 more CLS and added eight CPU LUTs.

The standalone CPU comparison ran for 60,000 cycles, including 12,121 with the enable held off. We also checked 262,144 add/subtract input combinations. A standalone CPU lacks the system’s shared RAM read slots. We therefore ran separate startup and DMA tests with those slots active.

### After 60,000 matching cycles, why was the first word wrong?

V3.1.39 passed SRAM configuration verification. Mario then failed on the first word of USER1 readback. Lowering nominal TCK from 1 MHz to 250 kHz didn’t help. The CPU hadn’t even had a chance to execute the microcode we’d just optimized.

[V3.1.40](../report/jtag_sampling_v3.1.40.md) kept the CPU, memory control, PHY and clock constraints. We restored two-stage sampling for TCK, TDI, Capture/Shift, Update and USER1 select. Five FFs came back. Logic stayed at 2,815 and occupied CLS went from 1,956 to 1,964. The same Mario image passed all 18,434 words again. Restoring the sampling stage worked. Rerouting also changed physical delays, so we can’t pin the earlier fault on metastability in any particular signal.

Then we got one last report of silence. The APU, shared mixer and sample bridge in V3.1.40 matched the known-good V3.1.32 design. We reran the audio and packet tests. The answer came from the board. Mario was silent on the demo screen. Press Start, enter the level, and the sound comes on. When we recorded Mario and Balloon later, we made **entering the game** an explicit step. A recording of the title screen alone would have missed the feature we most wanted to show.

## 10. How much room did we get back?

We can account for the entire change from the four-channel Gowin build to the design we finally ran on the board. There’s a surprise if you draw the line at V3.1.29. All the work after that point *added* twelve logic units overall.

| Interval | Change in Logic | Change in occupied CLS | What we kept |
|---|---:|---:|---|
| V3.1.19 → V3.1.27 | −754 | −137 | Smaller audio, video, sprite, DMA and memory-adapter circuits |
| V3.1.27 → V3.1.28 | −647 | −183 | Custom HyperRAM PHY and single-word controller replacing vendor IP |
| V3.1.28 → V3.1.29 | −339 | −19 | Four voices sharing arithmetic, with sprites, mixing and decode sharing one RAM |
| V3.1.29 → V3.1.40 | +12 | +4 | A free RAM block, 16-bit loader addresses, two-stage sampling and four sets of voice state |
| **Total** | **−1,728** | **−335** | **Free CLS rose from 5 to 340. Free BSRAM rose from 0 to 1.** |

V3.1.28 and V3.1.29 together saved 986 logic units, 57.1% of the net reduction. On a Logic chart they both look impressive. Ask where we could place the next feature and the distinction matters. The first change freed 183 CLS. The second freed nineteen. The later versions spent a net twelve logic units and four CLS to leave a full BSRAM block available. A chart of logic usage alone would miss that gain.

### Nine on-chip RAM blocks and five clock domains

We finished with two SP and seven SDPB blocks. One block holds CPU work RAM, one holds the nametables, four hold CHR, one holds primary OAM and the palette, one holds secondary OAM plus mixer and decode tables, and one holds both Simple2x scanlines. Implementing the microstep ROM in logic freed the tenth block. The APU voice states remain in registers.

| V3.1.40 post-route clock domain | Target MHz | In-domain Fmax MHz |
|---|---:|---:|
| HyperRAM user logic | 75.000 | 85.102 |
| Secondary OAM, shared tables and APU slots | 10.714 | 49.522 |
| PPU | 5.357 | 11.776 |
| CPU work RAM | 5.357 | 36.836 |
| HDMI pixels | 25.200 | 62.201 |

The CPU gets an opportunity to advance at `75 MHz ÷ 42 ≈ 1.786 MHz` through a clock enable. There is no independent 1.786 MHz clock in the table.

Static timing analysis across the whole design still showed 276 endpoints with setup violations and none with hold violations. For example, `compact_bridge/rword_24_s0/Q` to `FrameInterrupt_s0/CE` was analyzed against a 13.333 ns relationship with −20.432 ns of slack. The five ticks calculated earlier tell us when a modeled memory request gets its ACK. That result alone cannot justify an exception for this data-to-control path. The enables, data hold interval and ACK relationship still need to be checked. We have yet to sign off timing for the complete design.

### Finding the exact implementation

When we wrote the Chinese retrospective, the published package, the public branch and the board in front of us were at three different revisions. V3.1.40 has since been merged and released. Here’s how to reproduce the design or follow the original evidence.

| What you want to inspect | Where to find it |
|---|---|
| The released board image and tools | [V3.1.40][release40] includes the bitstream, Gowin project, ROM loader and virtual gamepad. [V3.1.31][release] was the public package at the time of writing. |
| The public source at the time of the retrospective | In the [mainline snapshot][main] at `75476c2`, `VERSION` was V3.1.36 and the RTL came from `401385e`. The later experiments had yet to be merged. |
| The board recordings | [Pig, 18 seconds][pig] · [Mario, 15 seconds][mario] · [Balloon, 17 seconds][balloon]. All three were captured over HDMI from V3.1.40. The board emitted 48 kHz audio and the capture device recorded at 44.1 kHz. |
| The hardware behind the recordings | [Development commit `61006f4`][board40] on `exp/nes3139-cpu`. The tested bitstream’s SHA-256 is `A32A8F5CA7D527DD24A4220F0AA9B64074844ED8423328C7C6D23CED1808B5E4`. |
| The subsequent release | [Tagged source][tag40] and the [integration and rebuild record](../report/jtag_sampling_v3.1.40.md). The release includes the tested image. Rebuilding the packaged project changed only the creation-time comment. |

The original review revisited the historical RTL, commits, route reports, bitstream hashes, board logs and microcode truth table. It involved no new synthesis or board run. The recordings and listening notes came after the original V3.1.40 commit. The download log alone misses what happened once we entered the game.

We tested Mapper 0 with 16 or 32 KiB of PRG and either 8 KiB of CHR ROM or CHR RAM. The four voices are Pulse 1, Pulse 2, Triangle and Noise. Sprite DMA is enabled and DMC is off. Three games on this configuration tell us little about other mappers.

The next time we see a black screen, we’ll ask three questions first. Did the CPU itself read what the loader wrote? After the CPU wrote `$4014`, did it get the bus back? When the display moved on to the next frame, did the flag the program was waiting for change with it?

And the answer to our original question? **4,608 logic units were enough.** On V3.1.40, we pressed Start on the virtual gamepad. The scene began to scroll, and four voices reached the monitor over the same HDMI cable. The complete design used 2,815 logic units, down 1,728 or 38.0% from V3.1.19. The very first thing we cut to get a picture was sound. We got to keep it.

## Appendix — Post-route results for all 22 builds from V3.1.19 to V3.1.40

Gowin EDA V1.9.11.03 Education, GW1NSR-LV4CQN48PC6/I5. Every row covers the whole routed system. Logic includes LUT, ALU and ROM16. ROM16 was zero throughout. CLS counts occupied sections.

The V3.1.20 row is the build after the adapter work and before the HDMI changes. Both HDMI passes kept the same version number. We use V3.1.21 for the following APU build, in line with its board acceptance record. V3.1.34 was an experiment we rolled back. V3.1.35 resumed from the restored V3.1.32 design, so subtracting those adjacent rows would give a misleading estimate of the change.

| Version | Change retained or tested | Logic | LUT | ALU | FF | CLS | BSRAM |
|---|---|---:|---:|---:|---:|---:|---:|
| [V3.1.19][nrom] | Gowin IP and NROM with audio | 4,543 | 4,303 | 240 | 2,734 | 2,299 | 10 |
| [V3.1.20][bridge] | Full-word NROM writes and revised ACK | 4,497 | 4,257 | 240 | 2,717 | 2,297 | 10 |
| [V3.1.21][apu21] | Two HDMI passes, frame sequencer and noise timing | 4,306 | 4,068 | 238 | 2,664 | 2,274 | 10 |
| [V3.1.22][sweep] | Shared pulse sweep arithmetic | 4,281 | 4,056 | 225 | 2,678 | 2,273 | 10 |
| [V3.1.23][oam] | Independent write port for secondary OAM | 4,211 | 3,986 | 225 | 2,437 | 2,266 | 10 |
| [V3.1.24][tnd] | Secondary OAM shares RAM with the TND table | 4,130 | 3,905 | 225 | 2,448 | 2,254 | 10 |
| [V3.1.25][palette] | Primary OAM shares RAM with the palette | 3,980 | 3,755 | 225 | 2,297 | 2,194 | 10 |
| [V3.1.26][scale] | DMA, coordinates and scaling | 3,860 | 3,635 | 225 | 2,259 | 2,177 | 10 |
| [V3.1.27][sprite] | Reused sprite pattern shift paths | 3,789 | 3,564 | 225 | 2,259 | 2,162 | 10 |
| [V3.1.28][compact] | Custom HyperRAM PHY and single-word controller | 3,142 | 2,937 | 205 | 1,573 | 1,979 | 10 |
| [V3.1.29][slots] | Time-shared APU and table reads | 2,803 | 2,619 | 184 | 1,672 | 1,960 | 10 |
| [V3.1.30][lfsr] | Restored address width and added audio LFSR | 2,813 | 2,629 | 184 | 1,663 | 1,947 | 10 |
| [V3.1.31][micro] | Removed dedicated microcode ROM | 2,972 | 2,788 | 184 | 1,681 | 2,005 | 9 |
| [V3.1.32][cpu32] | Shared 41 distinct control words | 2,881 | 2,697 | 184 | 1,681 | 1,971 | 9 |
| [V3.1.33][ff33] | Upper 32 bits of each voice moved into RAM | 2,975 | 2,791 | 184 | 1,509 | 1,971 | 9 |
| V3.1.34 | Two RAM words per voice, rolled back | 3,050 | 2,866 | 184 | 1,401 | 1,964 | 9 |
| [V3.1.35][status] | Single-stage sampling and revised PRG start | 2,898 | 2,714 | 184 | 1,676 | 1,969 | 9 |
| [V3.1.36][status] | Restored `PRG_START` | 2,881 | 2,697 | 184 | 1,676 | 1,971 | 9 |
| V3.1.37 | Split arithmetic and precomputed mixer indices | 2,792 | 2,700 | 92 | 1,667 | 1,960 | 9 |
| V3.1.38 | Restored runtime mixer indexing | 2,840 | 2,729 | 111 | 1,667 | 1,973 | 9 |
| V3.1.39 | Overlapping decode and native add/subtract | 2,815 | 2,704 | 111 | 1,667 | 1,956 | 9 |
| **V3.1.40** | **Restored two-stage USER1 sampling** | **2,815** | **2,704** | **111** | **1,672** | **1,964** | **9** |

To inspect the original development records without switching worktrees, use a clone that contains the corresponding commits. The first command needs the retained V3.1.34 experiment. The other three use the original document paths at `61006f4`.

```powershell
git show c4102bd:NES_TangNano4K/docs/apu_state_v3.1.34.md
git show 61006f4:NES_TangNano4K/docs/alu_v3.1.37.md
git show 61006f4:NES_TangNano4K/docs/cpu_area_v3.1.39.md
git show 61006f4:NES_TangNano4K/docs/jtag_sampling_v3.1.40.md
```

To reproduce the microcode check, use the transition rules in `tools/generate_microcode_joint_lut.py` and `NES/fpganes/src/MicroCode.v` at the same commit. Grouped by `State` from 0 to 7, the reachable address counts are 256, 256, 159, 38, 188, 120, 68 and 30. For each address, evaluate the product terms `p`, then the matches `u`, then `Q` using the retained OR inputs for each bit. Regenerate the reachable set whenever reset or state transitions change.

The original development reports lived under `NES/fpganes_4k/impl/pnr/` in the 4K project. Current builds use `build/V3.1.40/impl/` under `NES_TangNano4K/`. Look in `pnr/NES4K.rpt.txt` for whole-system resources, `pnr/NES4K_tr_content.html` for clocks and individual paths, and `gwsynthesis/NES4K_syn_rsc.xml` for the synthesis hierarchy. The [report index](../report/README.md) groups the records by subsystem.

[gallery]: https://stonechs.github.io/nes-porting-to-tang-nano-4K/
[release]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/tag/V3.1.31
[upstream]: https://github.com/hi631/tang-nano-9K/tree/6fa10178213fdc6394f9221722bd59fd2d1386b5/NES/fpganes
[main]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/tree/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K
[v2]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/BUILD_VERIFICATION.md
[loader]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/dist/V3.1.31/load_rom_user1.py
[pad]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/dist/V3.1.31/virtual_controller.py
[bg-fetch]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/091974a0d947a6826798b1c99cbf65c8994eb50f/NES_TangNano4K/NES/fpganes/src/ppu.v#L442-L462
[v2-ppu]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/dist/V2/RELEASE.md
[ppu-clock]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/litex_ppu_jtag_clock.md
[hit]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/commit/0c0fc824e14c0b2b21ffecdda973cfaabec2d0ce
[latency]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/diagnostics/hyperram_latency_sweep/README.md
[flags]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/timing_fixes_v3.1.2.md
[probe]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/cpu_hyperram_access_probe.md
[litex-bus]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/data_access_timing_v3.1.1.md
[width]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/width_fix_v3.1.12.md
[dma]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/dma_parity_fix_v3.1.16.md
[ack]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/black_screen_ack_v3.1.18.md
[nrom]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/black_screen_nrom_v3.1.19.md
[nrom-bus]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/f6006917ad272c88222366e8fd8fb70ce720d8ea/NES_TangNano4K/NES/fpganes/src/nes.v#L283-L343
[nrom-fix]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/commit/f6006917ad272c88222366e8fd8fb70ce720d8ea
[bridge]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/hyperram_v3.1.20.md
[hdmi1]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/hdmi_area_v3.1.20.md
[hdmi2]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/hdmi_area_round2_v3.1.20.md
[apu21]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/apu_area_v3.1.20.md
[sweep]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/pulse_sweep_v3.1.22.md
[oam]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/ppu_oam_area_v3.1.23.md
[tnd]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/oam_tnd_v3.1.24.md
[palette]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/ppu_palette_v3.1.25.md
[scale]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/sprite_video_v3.1.26.md
[sprite]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/sprite_shift_v3.1.27.md
[compact]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/compact_hyperram_v3.1.28.md
[phy]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/2eb96340ac5829b70540a5da0f699ec0dff5a897/NES_TangNano4K/NES/fpganes/src/NES4KCompactHyperRAM.v
[phy-rx]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/2eb96340ac5829b70540a5da0f699ec0dff5a897/NES_TangNano4K/NES/fpganes/src/NES4KCompactHyperRAM.v#L80-L89
[phy-top]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/2eb96340ac5829b70540a5da0f699ec0dff5a897/NES_TangNano4K/NES/fpganes/src/NES_TN4K.v
[phy-select]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/2eb96340ac5829b70540a5da0f699ec0dff5a897/NES_TangNano4K/NES/fpganes/src/NES4KMemoryController.v
[slots]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/area_v3.1.29.md
[timer]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/apu_timer_fix_v3.1.1.md
[lfsr]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/jtag_hdmi_lfsr_v3.1.30.md
[micro]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/microcode_joint_v3.1.31.md
[cpu32]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/cpu_area_v3.1.32.md
[ff33]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/soc_ff_v3.1.33.md
[status]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/project_status.md
[jtag]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/75476c2e9fefef5c306adeeff1944018fd9a2259/NES_TangNano4K/docs/jtag_read_passthrough_v3.1.9.md
[pig]: https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/pig.mp4
[mario]: https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/mario.mp4
[balloon]: https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/balloon.mp4
[release40]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/tag/V3.1.40
[board40]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/commit/61006f41b6958bba6857e8bc04b859ac98d35bb7
[tag40]: https://github.com/stonechs/nes-porting-to-tang-nano-4K/tree/V3.1.40/NES_TangNano4K
