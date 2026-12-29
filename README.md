# GES80chip
A geoxel NES/SNES SOC which requires no memory.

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
