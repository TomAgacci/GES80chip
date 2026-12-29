# GES80chip
A geoxel NES/SNES SOC which requires no memory.

# TAMA-GES80-P Rev. 0.34 — Expansion chip compatibility targets

**Status:** Proposed emulation targets, not verified compatibility. The existing `ges80_expansion.sv` implements an external cartridge request/data bridge only; it does not internally emulate these coprocessors. No listed chip has been verified as internally reproduced.

## SNES cartridge enhancement chips

| Chip | Intended function | Status |
|---|---|---|
| Super FX (MARIO CHIP 1 / GSU-1) | Polygon and graphics processing | Planned |
| Super FX 2 (GSU-2) | Enhanced graphics processor; Doom and Yoshi’s Island target | Planned |
| DSP-1 / DSP-1A / DSP-1B | Geometry and mathematical operations | Planned |
| DSP-2 | Bitmap manipulation | Planned |
| DSP-3 | Data processing and game-specific calculations | Planned |
| DSP-4 | Perspective and projection calculations | Planned |
| SA-1 | Enhanced 65C816-class processing and cartridge support | Planned |
| Cx4 | Geometry and wireframe calculations | Planned |
| S-DD1 | Graphics data decompression | Planned |
| SPC7110 | Data decompression and mapping | Planned |
| OBC-1 | Object attribute processing | Planned |
| ST010 | Game-specific mathematical processing | Planned |
| ST011 | Game-specific AI processing | Planned |
| ST018 | ARM-based game-specific coprocessor | Planned |
| S-RTC | Real-time clock | Planned |
| SPC7110 RTC | Real-time clock variant | Planned |
| Super Game Boy / ICD2 | Game Boy subsystem interface | Planned |
| MSU-1 | Modern homebrew media expansion (not an original commercial SNES chip) | Planned |

## NES expansion targets (proposed additional scope)

| Chip or mapper family | Intended function |
|---|---|
| MMC1 | Bank switching and mirroring |
| MMC2 / MMC4 | Latch-controlled graphics banking |
| MMC3 / MMC6 | Banking and scanline interrupts |
| MMC5 | Advanced banking, graphics and audio |
| VRC2 / VRC4 | Banking and interrupts |
| VRC6 / VRC7 | Banking and expansion audio |
| Namco 163 | Banking and wavetable audio |
| Sunsoft FME-7 / 5B | Banking, interrupts; 5B expansion audio |
| Bandai FCG / LZ93D50 | Banking and cartridge peripheral control |
| UxROM / CNROM / AxROM | Basic discrete-logic mapper families (not necessarily dedicated chips) |

NES mapper targets above are a proposed compatibility checklist, not a claim that the existing NES RTL supports them or an exhaustive mapper inventory.

## Integration requirements

All future mutable coprocessor storage is intended to use integrated TAMA-PAM16, without conventional SRAM/DRAM fallback. Each chip requires its own functional RTL, timing tests, cartridge mapping and game verification. Existing external cartridge bridge is not internal chip emulation.

## License
Project documentation designation: Creative Commons Attribution-NonCommercial-NoDerivatives 4.0 International (CC BY-NC-ND 4.0). https://creativecommons.org/licenses/by-nc-nd/4.0/ . Third-party names and rights are unaffected.


# TAMA-GES80-P Rev. 0.34 — Engineering / machining review package

**FABRICATION PROTO. ONLY BASE ON THIS MASTER** This archive gathers the actual existing RTL sources, reference tests and historical integration designs. It does not contain GDSII, foundry-qualified PAM layout, Gerbers, or a completed SRAM-free console. Do not submit it as manufacturing artwork.

FOR MACHINISTS

## Architecture target
Integrated TAMA-PAM16 ferroelectric acoustic medium as exclusive mutable storage; no conventional SRAM/DRAM or external memory fallback. Quantitative slopes and residuals, virtual drive, power-meter calibration, NES graphics unchanged and SNES Geoxel compatibility are design objectives. The physical medium retains information; it is itself storage.

## Archive organization
- controller/: Rev 0.34 controller, CRC32C, pulse decoder, arbiter and reference results.
- arbiter/: Rev 0.32 standalone arbitration testbench and scheduling reference.
- legacy_console/: Rev 0.26 GES80 console and sideband PAM model. Still contains conventional RAM; **not production RTL**.
- pulse_reference/: Rev 0.13 regenerative delay simulation. Not a physical macro.
- physical/: proposed carrier geometry and physical development requirements.

These are separate revisions; do not compile all directories together. The controller is not yet connected to console CPU/GPU/APU buses. No physical macro is supplied.

## Controller record format
Two 20-nibble slots per byte; marker, 32-bit generation, byte, CRC32C, spare nibble. Commit marker written last after readback. Atomic durable nibble programming and ordered completion required from macro. CRC polynomial reflected 0x82F63B78; pulse decoder accepts 16 states and quarter-reference-tick tolerance. 21-bit material address gives 1 MiB raw at four bits per element and 52,428 protected bytes before triple redundancy. No quantitative compression in this controller yet.

## Verification
Independent reference results: CRC check E3069283, 21 interruption boundaries, 48 ideal pulse cases. Arbiter reference: 100,000 scheduling cases. Not HDL simulation; no FPGA or silicon verification. Controller has no timeout; physical macro must implement ready/fault protocol. Power loss must reset/drain arbiter and backend together. Unwritten reads fault. Full console compatibility, including Doom, unverified.

From controller/: `iverilog -g2012 -s pam_controller -o sim pam_controller.sv pam_pulse_decoder.sv` (elaboration only).
From arbiter/: `iverilog -g2012 -s tb_pam_arbiter -o sim pam_arbiter.sv tb_pam_arbiter.sv && vvp sim`.

## Release gates
Characterize PAM cells, calibrate states, qualify endurance and retention, implement physical macro and adapter, remove legacy RAM, integrate all buses, verify CRC/atomic recovery and timing, synthesize, run DRC/LVS/STA and obtain foundry signoff. No fabrication authorization.

## License
Project documentation license designation: Creative Commons Attribution-NonCommercial-NoDerivatives 4.0 International (CC BY-NC-ND 4.0), https://creativecommons.org/licenses/by-nc-nd/4.0/ . Existing source notices retained; third-party rights are not changed. No warranty.
