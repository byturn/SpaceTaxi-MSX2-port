# Space Taxi (C64, 1984) -> MSX2 port

Work in progress: a machine translation of the C64 engine (6502 -> Z80) plus a hand written MSX2 platform layer (SCREEN 5, hardware sprites).

* `disasm/` - Ghidra scripts and label files used to reverse engineer the C64 disk (the disk image and extracted files are not included).
* `msx2/` - the port: `DESIGN.md` (decisions), `docs/PORT.md` (pipeline, memory model, platform contract), `tools/` (extractors, translator, ROM builder, tests),
  `art/` (hand drawn sprite sources), `src/` (platform source).

You need your own copy of the C64 disk image: put it at `space taxi (1984)(-).d64`, extract the files to `disasm/prg/` (and `disasm/bin/` for the stripped engine, see docs),
then `python -I msx2/tools/mkrom.py` builds `msx2/build/spacetaxi.rom` (KonamiSCC mapper, 256 KB; needs sjasmplus).  `bash msx2/tools/run.sh msx2/tools/play.tcl` runs it in openMSX.
