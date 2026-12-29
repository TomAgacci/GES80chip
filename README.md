UPDATE
# TAMA-GES80-P Rev. 1.0 RC304 — Machining engineering review

## Release status
Engineering draft only. Not fabrication-ready. Opcode inventory is not verified instruction execution. Icarus invocation returned exit 127 (command not found). No synthesis, timing closure, physical PAM qualification or original gameplay has been demonstrated.

## Inventory and design targets
NES 151, SNES 256, inventory coverage 100% each; one unified RTL file, one quantitative array, 16 PAM ports, zero Reduction ROM, zero conventional RAM fallback. Architectural targets require synthesis verification.

## Build
On Debian/Ubuntu:
```sh
sudo apt-get update && sudo apt-get install -y iverilog
bash build_rc304.sh
```
The build script preserves compiler exit status and writes RC304_compile.log. A successful compile does not establish functional correctness.

## Package contents
Unified SystemVerilog source, opcode inventory CSV, build script, release checklist, SHA-256 manifest, and this README. Earlier PAM engineering documentation is included when available, for reference only, not as production masks.

## Manufacturing gates
1. Compile and elaborate; resolve all errors and review warnings.
2. Test all 407 profile-specific opcode entries, addressing, flags, interrupts, native/emulation widths and bus timing.
3. Verify original NES and SNES cartridge gameplay, video, audio, controller and expansion compatibility.
4. Characterize physical PAM retention, endurance, latency, bandwidth, error rates and process integration; verify 16-port arbitration and absence of RAM fallback.
5. Select foundry PDK and qualified PAM macro; synthesize, place and route, extract parasitics, close timing, power and signal integrity; perform DRC/LVS/ERC and packaging checks.
6. Produce foundry-approved GDSII/OASIS, netlist, pinout, package drawings, test vectors and signoff reports. These are NOT supplied because they have not been established.

## License
Documentation designated Creative Commons Attribution-NonCommercial-NoDerivatives 4.0 International (CC BY-NC-ND 4.0), subject to underlying rights. https://creativecommons.org/licenses/by-nc-nd/4.0/ . Third-party material retains its own license. No warranty or fabrication authorization implied.


# TAMA-GES80-P / P.A.M.™ Chipless RAM
## Engineering encyclopedia, machining review and license — Rev. 0.46

## Table of contents
1. Project identity and release status
2. Architecture and compatibility contract
3. Electrical and pulse mathematics
4. Regenerative acoustic medium
5. Quantitative minimizer and residual generator
6. Virtual drive, records and capacity
7. CRC, arbitration and power loss
8. Graphics and expansion encyclopedia
9. Revision evidence and tests
10. Machining and fabrication specification
11. License and attribution
12. References

## 1. Project identity and release status

TAMA-GES80-P Rev. 0.46 documentation consolidation; latest available implementation Rev. 0.45. P.A.M.™ means Persistent Acoustic Medium in this project; Chipless RAM means no separate conventional RAM and no conventional SRAM/DRAM fallback, not absence of physical information storage. TAMA-PAM16 is the proposed 16-state material macro. TAMA-5602G is the NES island; TAMA-8600K-S inspired Geoxel/Hive graphics. The product aims to reproduce NES and SNES behavior plus cartridge expansions through shared native quantitative execution. This is a research engineering release, NOT fabrication artwork. No complete console, foundry macro, or verified silicon exists. The source archives physically available for this release are Rev. 0.35, 0.40, 0.42 and 0.45; earlier releases are described historically, not silently reconstructed or claimed included.

## 2. Architecture and compatibility contract

```text
NES / SNES / cartridge expansion profiles
             |
Reduction ROM -> native micro-operations -> Geoxel / DSP / CPU
             |
PAM arbiter -> virtual physical drive -> slope/residual minimizer
             |
CRC / atomic controller -> TAMA-PAM16 -> pulse/TDC decoder
             |
Binary reconstruction -> original observable outcomes
```
Preserve NES graphics unchanged; SNES native tile/sprite priorities, color math, Mode 7 and original geometry. HDTV-style 1920x1080 4:3 reconstruction is an output option, not native rendering. No independent artificial blur, texture enhancement or CRT simulation. NES 256x240; SNES commonly 256x224, other high-resolution/interlace modes required. SNES 15-bit RGB, HD output 24-bit RGB. Native timing must not accelerate with display clock.
NES CPU target 6502 variant including interrupts, DMA, page penalties, decimal disabled. SNES 65C816 native/emulation, 24-bit addressing, 8/16-bit registers, DMA/HDMA, arithmetic and variable bus cycles. SPC700/S-DSP: eight voices, BRR, ADSR, Gaussian interpolation, echo, pitch modulation, noise, nominal 32 kHz stereo. None complete in available package.

## 3. Electrical and pulse mathematics

V voltage, I current, R resistance, P power, E energy, t time, f frequency. R=V/I (I nonzero), P=VI, E=integral V(t)I(t)dt, constant E=VIt; sampled E≈sum(Vk Ik Δt). f=1/T. Meter calibrates voltage/current/time, not an independent information store. Generator needs a reference oscillator, ADC/current sensing, TDC/DTC and power conditioning.
NES PPU reference 5.369318 MHz; CPU 1.789773 MHz, ratio 3:1. SNES master 21.477272 MHz; T≈46.56 ns; 16x reference 343.636352 MHz, fine tick≈2.91 ns. Original pulse t=t0+NΔt; N=round((t−t0)/Δt). Example 10 ns offset, 1 ns step, 0..255 ->10..265 ns. Rev006 t=(N+1)/f, 1..256 ticks.
Timing tail T1=N+1, T2=257−N, sum=258; N=178 ->179,79. Internal shift to180,78 silently yields179 unless redundancy/CRC catches it. Continuous normalization N=round(258*T1/(T1+T2))−1. Common scale cancels, within-symbol differential drift does not. ppm=10^6*(f−f0)/f0. TDC resolution alone does not establish jitter tolerance. Raw byte rate f/258≈83,245 B/s; 64 KiB≈0.787 s, 256 KiB≈3.149 s. Parallel independent lanes multiply rate; triple redundant lanes do not. Binary 2 ticks/bit=16 ticks/byte≈1.342 MB/s; four-position residual slots 5 ticks each, 20 ticks/byte≈1.074 MB/s.
PAM symbol D=0..15; width=(D+1)Tref; recover round(width/Tref)−1; reject if reference zero, symbol outside range, or abs(width−(D+1)Tref)>Tref/4. Ideal model, not a measured material transfer function.

## 4. Regenerative acoustic medium

Rev013 digital loop 24,808 fine samples = 8 + 6*4128 + 32; period≈72.19 µs. Shift bits are physical information equivalents; simulation-only transport delay is not synthesizable acoustic hardware. One six-byte frame includes two payload bytes, two length bytes, CRC16. ADD 1 repeated 1,000 times gives 232 modulo256. Acoustic path L=vτ: v=3000 m/s ->216.58 mm; electrical/fiber v≈2e8 m/s ->14.44 km. Proposed 10x10 mm die, 28 x 8 mm folded segments ≈224 mm, 74.67 µs, 50 µm assumed routing pitch, area≈11.2 mm²/loop, 33.6 mm² triple. These are geometric estimates excluding bend/transducer/spacing overhead. Optimized ~100 encoded bytes/loop; ~2622 independent loops for 256 KiB before overhead. Waveguide attenuation, dispersion, noise, crosstalk and energy must be measured. Pulse recirculation needs energy and regeneration; it is volatile.
Persistent alternative: program ferroelectric material state directly in acoustic resonator/waveguide; probe response via phase/amplitude/frequency. Candidate thin-film lithium niobate. Classifier D=argmin_k ||x−c_k||, calibrated response vectors. B=16Dhigh+Dlow. No power-off acoustic motion required; polarization stores information. FENA research is preliminary evidence, not PAM qualification. Start two states then 4/16 only if margins hold. Temperature, aging and switching disturb require characterization.

## 5. Quantitative minimizer and residual generator

Linear prediction P_n=(A+nS) mod256. Additive residual B_n=(P_n+R_n) mod256; XOR variant R_n=B_n XOR P_n, B_n=P_n XOR R_n. Quadratic P_n=(A+nS+Q*n*(n−1)/2) mod256. Example 8,12,16,20,24,28,32,36 -> base8 slope4 length8, 3 bytes vs8 (62.5% before framing). For original 231 predicted16, XOR residual247; 247=11110111 -> two-bit symbols 11,11,01,11 -> positions4,4,2,4. Four fixed five-tick slots. Noncompressible data requires full residual capacity; raw escape mode must be available. Select least total encoded size including indexes and checksums. Modes: raw, constant, slope, quadratic, XOR pattern, repeated pattern, sparse residual, ROM reference. Compression ratio C=original bytes/encoded bytes; reduction=1−1/C. 256 KiB at ratios2/4/8/16/64/256 gives128/64/32/16/4/1 KiB before overhead. No universal compression or recovery from erased state. Information bound: 8N bits distinguish 2^(8N) arbitrary N-byte contents. Outcome equivalence F_GES80(I,S)=F_original(I,S) includes flags, events, memory and timing, not just math.

## 6. Virtual drive, records and capacity

32-bit logical space 2^32 bytes=4 GiB, 512-byte sectors=8,388,608. B(s,n)=((A_s+nS_s+Q_s*n*(n−1)/2) mod256) XOR R(s,n). Sparse zero/ROM sectors may be implicit; physical allocation must enforce capacity. QSTORE/QREAD/QWRITE/QREGEN/QCRC/QRAW; VPD_INIT/READ/WRITE/SEEK/EXPAND/MINIMIZE/REFRESH/VERIFY/DELETE/CAPACITY; PULSE_PROGRAM/PROBE/PERSIST/RESTORE/COMMIT/ERASE are proposed commands, not implemented ISA.
Base SNES WRAM128 KiB, VRAM64 KiB, audio64 KiB =256 KiB plus 544 B OAM,512 B CGRAM and expansion storage. NES CPU RAM2 KiB, nametable2 KiB, OAM256 B plus palette/cartridge requirements. Proposed logical 0x00000–1ffff CPU, 0x20000–2ffff video, 0x30000–3ffff audio. NES shares regions. GSU cache default 0x8000–81ff conflicts with CPU region unless reserved/remapped.
16 states=4 bits/element; capacity=floor(elements*log2(states)/8) for powers of two. 256 KiB needs 2,097,152 binary elements or 524,288 16-state elements. Triple copies1,572,864; 21-bit material addresses give2,097,152 elements=1 MiB raw; three 256 KiB copies consume768 KiB before overhead. Prototype arrays 1,256,4096,16384,65536,262144,524288,2097152 elements yield 4 bits,128 B,2/8/32/128/256 KiB,1 MiB. Current Rev034 format two 20-nibble slots per byte; marker A, generation32, data8, CRC32, spare4; 40 elements=20 raw bytes/logical byte. floor(2^21/40)=52,428 usable bytes; triple copies ~17,476 bytes. 256 KiB usable at that format needs10,485,760 elements before triple. Block-level record overhead proposal: for payload B and metadata H bytes, two slots and r copies cost 2r(B+H) raw bytes; efficiency B/[2r(B+H)]. Capacity and throughput are major unresolved barriers.

## 7. CRC, arbitration and power loss

CRC16 CCITT-FALSE polynomial0x1021 initial0xffff check0x29b1; CRC32C reflected0x82f63b78 initial/final XOR0xffffffff check0xe3069283 for ASCII 123456789. CRC detects errors, not correction. Triple majority bit m=(a&b)|(a&c)|(b&c). Independent single-lane corruption correction; common-mode faults can survive vote; CRC collision possible. Six arbiter clients NES CPU, SNES CPU, Geoxel, audio, DMA, DSP/GSU. Round robin owner=(last+1) mod6 with scan over pending clients, one outstanding request. Valid/ready transfers at rising edge; hold response until accepted. Reset/drain shared backend; no deadline guarantee.
Atomic protocol: scan valid records; check address/data/generation CRC; choose highest valid generation; invalidate inactive slot; program; probe; verify; commit marker last; acknowledge. Requires atomic durable cell programming, ordered completion, no delayed stale writes. Generation wrap refused. Interrupted write may retain old or new record; failed acknowledgement not proof of rollback. Rev034 scan reads both records; no true triple-lane integration or block transactions. No conventional RAM fallback.

## 8. Graphics and expansion encyclopedia

SNES modes: 0 four 2bpp BG; 1 two4bpp+one2bpp; 2 two4bpp offset-per-tile; 3 8+4bpp; 4 8+2bpp; 5 high-res4+2bpp; 6 high-res4bpp offset; 7 affine with EXTBG. Affine x'=a*x+b*y+tx, y'=c*x+d*y+ty; reproduce native fixed-point rounding/wrap. Super FX 16x16-bit registers, 512-byte instruction cache=32 lines x16. Rev042 experimental base1/mul2 enabled cycles, not native timing. Rev045 tile offset=B+16 floor(p/2)+2y+(p mod2), mask=128>>x; change byte=(old & ~mask)|(color_bit?mask:0); read pixel=sum(bit_p*2^p). 2/4/8bpp plot 4/8/16 byte transactions, read2/4/8. No atomic multi-plane pixel, native screen mapping or true pixel cache yet.

| Expansion | Original role / target |
|---|---|
| MARIO CHIP 1 / GSU-1 | Super FX programmable polygon and plot engine; Star Fox |
| GSU-2 | Later Super FX; Doom, Yoshi’s Island |
| DSP-1 / 1A / 1B | Fixed-point geometry, rotation, projection; Mario Kart |
| DSP-2 | Bitmap manipulation; Dungeon Master |
| DSP-3 | Game-specific processing; SD Gundam GX |
| DSP-4 | Perspective projection; Top Gear 3000 |
| SA-1 | Enhanced 65C816, DMA and mapping; Mario RPG |
| Cx4 | Wireframe math; Mega Man X2/X3 |
| S-DD1 | Graphics decompression; Star Ocean |
| SPC7110 | Data decompression and mapping |
| OBC-1 | Object attribute processing |
| ST010 | Racing arithmetic |
| ST011 | Shogi computation |
| ST018 | ARM-based coprocessor |
| S-RTC / SPC7110 RTC | Clock/calendar |
| Super Game Boy / ICD2 | Game Boy interface and execution |
| MSU-1 | Homebrew streamed media, not original commercial chip |
| NROM | Fixed mapping |
| MMC1 | Serial bank/mirroring control |
| MMC2 / MMC4 | Latch-controlled CHR banking |
| MMC3 / MMC6 | Banking, scanline IRQ; MMC6 RAM control differs |
| MMC5 | Extended graphics, banking, audio, multiplication |
| UxROM / CNROM / AxROM | PRG banks / CHR banks / 32 KiB PRG and single-screen mirroring |
| VRC2 / VRC4 | Banking; VRC4 IRQ |
| VRC6 / VRC7 | Expansion audio, banking and IRQ |
| Namco163 | Wavetable audio and banking |
| FME7 / Sunsoft5B | Banking and IRQ; 5B audio |
| Bandai FCG / LZ93D50 | Banking and board-specific peripheral control |

Only partial mapper and GSU arithmetic RTL exists. Rev040 profiles 1..21 reserved; external dispatch is not internal emulation and is not a PAM-only implementation. GSU ALU subset STOP,NOP,LSR,ROL,SWAP,NOT,ADD,ADC,SUB,AND,BIC,MULT,UMULT,OR,XOR. Missing native fetch/pipeline/branch/immediate/flags details, full caches, timing, interrupts, DSP and decompression. No original game verified. Shared micro-ops proposed QADD/QSUB/QMUL/QDIV/QSHIFT/QROTATE/QMAC/QPLOT/QBITPLANE/QDECOMPRESS/QPAMREAD/QPAMWRITE/QBRANCH/QIRQ/QWAIT.

## 9. Revision evidence and tests

Historical conversation reports (not rerun for this release): 006 256 ideal mappings; 007 complementary tails 514 cases; 008 CRC/triple lanes 1,048,576 recovery and 100,000 arithmetic cases reported; 009 burst and constant drift tests, dynamic ramp failures; 010 2,336 cases (1,434 recovered,902 rejected), ideal slot normalization; 011 20,738 integer-reference checks; 012 LOAD10 ADD20 MUL3 ->90; 013 1,000 recirculations ->232; 014–020 acoustic, folded, slope, virtual drive and persistent medium proposals; 021 128,000 reference bytes/1,000 cycles, archive packaging failed historically; 022–025 macro/interface/qualification specifications; 026 sideband integration, legacy NES RAM remains; 027–031 PAM-only architecture; 032 reference 100,000 arbitration cases,98,523 grants; 033 controller draft; 034 CRC standard check,21 interruption boundaries,48 ideal pulse cases; 035 8,192 UxROM address bounds; 036–039 outcome translation specifications; 040 100,000 ADD overflow identities; 041 requirements; 042 544 cache address/completion reference cases; 043–044 requirements; 045 17,664 tile reference cases; 046 block/parallel optimization proposal. These are historical software/reference results or plans, not current HDL simulation or hardware proof. Earlier demos included JS pulse, timing-tail, dual NES/SNES-style games (not emulators), burst and drift tests. No prior source archive outside the available list is claimed recovered.
Available files: Rev035 NES mapper, Rev040 ALU/dispatch, Rev042 execute/cache, Rev045 fetch/registers/prefix/plot/pixel-write adapter plus previous modules. Read each archive README; avoid duplicate module declarations by compiling one revision at a time. `iverilog -g2012 -s tb_gsu_execute -o sim gsu_translate.sv gsu_execute.sv tb_gsu_execute.sv && vvp sim` from Rev042. No compiler execution in this consolidation.

## 10. Machining and fabrication specification

**REVIEW ONLY / DO NOT FABRICATE.** Proposed die envelope 10 x 10 mm, no floorplan validated. Proposed carrier 100 x 80 x 1.6 mm; four nominal 3.2 mm mounting holes, centers (5,5),(95,5),(95,75),(5,75) mm from lower-left; outline ±0.2 mm, hole position ±0.15 mm. These are illustrative mechanical requirements, not a PCB release. No package/pinout, voltage rails, mask layers, PCB routing, or pad geometry qualified.
Layer concept: passivation; program electrodes; ferroelectric acoustic storage; transducers; mixed-signal control/TDC; CMOS processing. Foundry must approve material integration/thermal budget, isolation, electrode stack and packaging. No process dimensions or program voltage guessed.
Qualification goals (not measurements): 16 states, 10 years retention, initially 10^9 writes, 10^12 reads, −40 to85°C, <100 ns random read, <10 pJ/bit read, <100 pJ/bit write. Endurance lifetime seconds=cycles/write rate; 10^9 at 1 MHz is 1000 s (~16.7 min), so frequently rewritten state needs much better endurance or wear management. Characterize single element then 16x16, 64x64, larger arrays; measure distributions, read disturb, adjacent writes, BER, power loss and temperature. Instruments pulse generator, VNA, oscilloscope, parameter analyzer, PFM and thermal chamber.
Release gates: finish CPU/PPU/APU/expansion cores; route all buses with deadline scheduling; qualify PAM macro and adapter; synthesize and audit zero inferred conventional SRAM/DRAM; verify reference equivalence and actual games; select foundry PDK; DFT/scan, floorplan, CTS, routing, extraction; STA across PVT, IR/EM, DRC/LVS/ERC, antenna, ESD; signoff GDSII/OASIS, LEF, Liberty, SPICE/CDL, gate netlist, DEF, SDC, SPEF, pad/bond/package docs and test plan. Icarus/Verilator, Yosys, OpenROAD/OpenLane, Magic/KLayout, Netgen, ngspice/COMSOL are candidate tools. SKY130 is digital test starting point, not PAM foundry process. EUROPRACTICE/imec/SINTEF potential research access, not agreed supplier. No signoff data provided.

## 11. License and attribution

# P.A.M.™ Chipless RAM — documentation license notice

Proposed designation for original project documentation by its authorized rights holder: Creative Commons Attribution-NonCommercial-NoDerivatives 4.0 International (CC BY-NC-ND 4.0). Attribution: credit TAMA-GES80-P / P.A.M.™ Chipless RAM project and the actual rights holder identified by the publisher. Share unmodified material noncommercially with attribution and license link; adapted material may not be distributed under this license. Applicable exceptions remain unaffected. Official legal terms: https://creativecommons.org/licenses/by-nc-nd/4.0/legalcode.en . This notice is not a replacement for the legal code. No warranty. Existing code and third-party notices remain unchanged; no rights in Nintendo names, firmware or ROMs granted. P.A.M.™ is a proposed project mark, not a claim of registration or clearance. CC does not grant trademark or patent rights or exclusive ownership of mathematical ideas. Separate authorized patent/trademark and hardware fabrication permissions may be necessary, particularly for commercial manufacture. Confirm ownership before publication; obtain legal review for hardware/IP licensing.

## 12. References

Project conversation and available source archives are primary evidence of implementation status. External technical references for further validation: https://www.nesdev.org/wiki/Mapper ; https://www.nesdev.org/wiki/Nintendo_MMC1 ; https://sneslab.net/wiki/Super_FX_opcode_matrices ; https://wiki.superfamicom.org/super-fx-opcode-matrix ; https://arxiv.org/abs/2101.01626 ; https://arxiv.org/abs/2505.23100 ; https://doi.org/10.21203/rs.3.rs-10808726/v1 (preprint); https://skywater-pdk.readthedocs.io/ ; https://europractice-ic.com/ ; https://creativecommons.org/licenses/by-nc-nd/4.0/legalcode.en . These are background, not certification.

## Archive manifest

```text
GES80_P_rev035_Expansion_RTL.zip  SHA256 ec64aabaa2b67180781bbde4a74cff1f3028250c621b3a66f5c3e155fd958e1f
GES80_P_rev040_Expansion_Translator.zip  SHA256 f40ee3f9843da6d06a661991a94a12d716de0ddd34956a8647718c4f1b2f866f
GES80_P_rev042_GSU_PAM_Cache.zip  SHA256 df48fce9a15a628a1208153731d2d35f56dbff80a273b218f3ef6b4e89eebe81
GES80_P_rev045_Quantitative_GSU.zip  SHA256 a4c5f6ec062d9c6a1c9e6dff06af072ec566f585942168abacbb3c18a9197a8a
```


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
