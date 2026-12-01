# Space Taxi MSX2 port - pipeline and platform contract

Design decisions (display, sprites, frame budget) are in `../DESIGN.md`. This file covers the extractor, the 6502->Z80 translation
and what the hand-written platform layer must provide.

## Pipeline (all under tools/, run from msx2/)
| step | command | output |
|---|---|---|
| sprites | `python -I tools/build_sprites.py`, `build_walkers.py`, `build_fx.py` | `out/*_sprites.bin` |
| levels + charset | `python -I tools/extract_levels.py` | `data/level_X.scr/.col/.par/.tail`, `data/charset6.bin`, `data/levels_report.txt` |
| analysis | `python -I tools/t6502/analyze.py` | `docs/translate_analysis.txt` |
| measured RAM writes | `python -I tools/t6502/dynwrites.py` | `docs/dyn_writes.txt` (cross-check of the EMB regions) |
| translation | `python -I tools/t6502/tz80.py` | `src/game.asm` (engine), `src/levels.asm` (25 hook modules), `src/syms.inc`, `docs/tz_report.txt` |
| syntax check | `python -I tools/t6502/stubcheck.py` | assembles both with stub platform symbols (sjasmplus); currently 0 errors, 21.8 KB total incl. RAM images |

Generated files (`src/game.asm`, `src/levels.asm`, `src/syms.inc`) are never edited by hand: change `tz80.py` (config tables at the top) instead.

## Source facts (engine TAXI_CMD $4000-$752F, see translate_analysis.txt)
4358 reachable 6502 instructions (10 KB) -> ~11 KB Z80. Only 45 distinct opcodes: no BIT / SED / PHP / PLP / V-flag branches / (zp,X).
Hardware use: VIC (sprite regs, colors, collision $D01E/$D01F), SID (sounds), CIA1 joystick $DC00, color RAM, screen RAM, ~14 KERNAL calls
(loader, hiscore save, GETIN, STOP). 19 zero page locations. One RTS-dispatch (menu return, patched), one `JMP ($A000)` (patched -> `plat_exit`).
Level modules (TAXI_MOD_x, 3000 B at $7530): screen 1000 + color dump 1000 + params/hook module 1000 (hooks translated per level: 5174 B of 6502 in total,
17 of 25 levels have real hooks; hooks poke screen RAM, color RAM, VIC D01C, SID, and redefine charset glyphs).

## Memory model (tz80.py)
* **Unmodified C64 image stays in ROM at the same addresses** ($4000-$752F in MSX page 1): read-only tables/strings keep their C64 address, so pointers
  made from immediates (`LDA #lo / STA $68 / LDA #hi / STA $69` for PRINT_STRING etc.) stay valid with no pattern matching.
* **Writable C64 memory is redirected to RAM blocks.** Absolute operands are mapped at translation time; `(zp),Y` pointers at run time by `mapp`
  (HL = C64 address -> Z80 address using `maptab`, rows = start, end, delta; unmapped addresses pass through = ROM).

| C64 range | Z80 symbol | size | notes |
|---|---|---|---|
| $00-$FF | `ZP` | 256 | only 19 locations used |
| $0400-$07FF | `SCR` | 1024 | screen codes; $07F8-$07FF are sprite pointers (platform reads them) |
| $D800-$DBFF | `COL` | 1024 | color RAM |
| $2800-$2FFF | `CHR` | 2048 | charset in RAM; glyph writes call `chr_mark` (HL = address written) so the 6x8 atlas can be refreshed |
| $7100-$72FF | `VARB` | 512 | engine variable block, initial image `ram_init_varb` |
| $7D00-$80FF | `LVP` | 1024 | level block (params, name, hook module cells/text), copied from the level `.par`+`.tail` when a level loads |
| 27 small cells in the image | `EMB0`..`EMB26` | 1-32 each | embedded variables (list `EMB` in tz80.py), initial values `ram_init_embK` |
| $D000-$D03F / $D400-$D41F / $DC00-$DC0F | `VIC` / `SID` / `CIA` | 64/32/16 | register shadows, the platform reads them each frame |
| $CB00-$CBFF | `MUS` | 256 | music-driver variables the engine pokes |
| $0270-$0297, $033C-$033F | `SYS1`, `SYS2` | 40, 4 | KERNAL variables (keyboard buffer count, temp) |
| $0900-$090F, $1770-$177F | `LD0`, `LD1` | 16 each | first bytes of files the loader reads (platform fills them: they select instructions / bonus screen variants) |

## Platform contract (symbols `game.asm` / `levels.asm` expect; implemented in src/main.asm, not written yet)
* **Replaced engine routines** (`REPLACED` in tz80.py): `plat_raster_off` ($4033), `plat_wait_vblank` ($404B, one call per VBLANK; the main loop calls it twice per iteration),
  `plat_sid_init` ($4092), `plat_delay` ($4101, X = ticks), `plat_sprites_out` ($4253) / `plat_sprites_in` ($4293) (shadow<->VIC sprite copies; here: update the hardware sprites from the shadow).
* **Hooks to level code:** `hook_66 hook_69 hook_6C hook_6F hook_72 hook_75` are called by the engine; implement as RAM trampolines (`jp mX_xxxx`) set when a level loads
  from the `lvl_X_hooks` table of `levels.asm` (6 entry points, `0` = none; many levels point all slots at a bare `rts`).
* **Hardware reads:** `hw_rd_joy` ($DC00 -> A, active low bits as on the C64), `hw_rd_collide_ss` / `hw_rd_collide_sb` ($D01E/$D01F: sprite-sprite and sprite-background
  collision bits, to be computed in software from C64-coordinate masks), `hw_rd_sid_rnd` ($D41B random byte).
* **Pointers / charset:** `mapp`, `chr_mark`.
* **KERNAL:** `k_getin` (MSX keyboard matrix rows 0-8 -> one PETSCII code per key press: letters, digits, space, RETURN $0D, BS/DEL $14, `-` `=` `,` `.`, SHIFT+1 = `!`; a held key is returned once, `gk_last`; used by the name entry and the title menus), `k_stop k_readst k_setlfs k_setnam k_open k_close k_chkin k_chkout k_clrchn k_chrout k_clall k_load k_save` (level loading = `k_load` of TAXI_MOD_x;
  hiscore save/load can be a no-op or SRAM later).
* **Other:** `music_init music_play music_play_sel` ($CC00/$CB02/$CB00, SID music driver -> PSG), `voice_speak` ($9802, blocking speech), `plat_exit` (was BASIC cold start).
* Also unresolved by design: the title/ending sprite uses (see DESIGN.md), SID sound-effect shadows -> PSG, border/background color writes (ignored).

## Verification (tools/t6502/difftest.py)
Lock-step differential test: py65 runs the original 6502 code, `z80sim.py` runs the translated Z80 (assembled by sjasmplus, symbols from `--sym`).
After every 6502 instruction the Z80 runs to the label `il_XXXX` of the new 6502 pc; A/X/Y, live flags (from `docs/tz_map.json`) and the memory writes
(Z80 addresses mapped back to C64 addresses; writes into the ROM image are errors) are compared. KERNAL, waits, music, hooks, joystick/collision/random reads are
Python events on both sides. Patched spans (menu return, drive check, `JMP ($A000)`) are special-cased in the harness.
Bugs it found: arrays crossing EMB cells (`$5254` table), flag liveness not propagated into callee entry (carry read by `fn_4056`), `PLA;PLA` return-address discards
(now one `pop hl`), `STOP_MUSIC` / `PLAY_SONG_WAIT` busy-waits (replaced), drive-check self-modification (`$5D3D`, skipped).
Result: `python -I tools/t6502/difftest.py 20000000 --mods` = 20,000,000 instructions, 2321 main-loop iterations, 8044 frames, **no divergence**.
`--mods` overwrites the running game's level module with each of the 25 TAXI_MOD files in turn (40 loop iterations each, lives = 9), so all 25 hook modules
and the engine paths they reach (menu, demo, crash/explosion, respawn, collision register reads, scoring screens) are compared instruction by instruction.
Test-environment notes: the Z80 test image is placed at $7D00; C64 data blocks (title $9000, logo $C600) are relocated; a collision function shared by both sides reads sprite data only from $2000-$3FFF.
Bugs found by the test (all fixed): arrays/strings that cross EMB cells (now whole strings are RAM: `$451A`, `$4A89-$4BA0`, `$595C-$59E3`, `$6C1E`, ...),
flags not propagated into callee entries or through hook calls (interprocedural liveness incl. engine<->hook units), `(zp),Y` address math clobbering a live carry,
`PLA;PLA` discards, drive-check self-modification, busy waits. Level code switches hooks off by writing RTS ($60) into a slot's first byte: the platform trampoline must test it
(`ld a,(LVP+slot) / cp $4C / ret nz`).
Not covered yet: a real pad landing / passenger pickup sequence (the scripted joystick never lands; WALK 0-9 only partly reached), speech, ending screens, the real
level-select path. Use state injection (as profile_states.py) or a better autopilot for that.

## Platform layer (built, boots in openMSX with the real Daewoo BIOS)
Build: `python -I tools/mkrom.py` (extract data, translate, generate tables, assemble banks, pack `build/spacetaxi.rom`, 128 KB ASCII16); run: `bash tools/run.sh tools/play.tcl`
(env PRESS = times of fire taps, SHOTS = screenshot times, TMO = seconds); `tools/peek.tcl` reads RAM bytes of the running game; `tools/dumpchr.tcl` dumps glyphs.
| bank | content |
|---|---|
| 0 (page 1, fixed) | C64 engine image at 4000h-752Fh (cartridge header patched over its first 16 bytes) + `src/core.asm` (resident, 7530h-7EFFh) + MAPD table (7F00h) |
| 1 | translated engine (`game.asm`) behind an export table (JP per C64 vector slot) |
| 2 | level hook modules (`levels.asm`), `hooktab`, stubs for the engine vector calls (`eng_far`) |
| 3 | `src/plat2.asm`: VDP init + palette, cell blitter, frame sync, glyph converter, loader |
| 4 | resource files (charset, title, logo, inst, end) with a directory |
| 5-7 | levels: RLE of screen codes, color dump, params + hook block; directory at the start of bank 5 |
* **core.asm** (page 1): `mapp` (pointer mapping, fast path via MAPD, slow rows in maptab), `dirty_hl` (queues screen/color cells, flags redefined glyphs), `chr_mark`,
  `p2_call` / `eng_far` / `bank_ldir` / `rle_decode` (bank switching that preserves the translated code's registers), hook trampolines (slot byte 4Ch / 60h), hardware reads
  (joystick port 1 and cursor keys / space are merged), KERNAL stubs, frame interrupt hook (H.KEYI).
* **Display**: SCREEN 5, 40x25 cells of 6x8 dots, 4 bits per dot; the C64 colour is renumbered so yellow/blue/red = palette 1/2/3 (sprite OR trick). `dirty_hl` collects changed cells,
  `frame_sync` waits for the vblank and redraws only those (or everything after a level load / charset change).
* **Glyphs**: `tools/glyph6.py` (reference) / `conv_glyph` in plat2.asm (checked against each other by `tools/t6502/test_glyph.py`): text glyphs (column 0 empty) get their ink merged to <= 5 columns
  (M keeps its V, T/I stems are 1 dot), graphics use the area resample.
* **Level data**: the loader decompresses a level into FBUF (shared 2 KB buffer, also used lazily for the title / logo files); the engine copies it to SCR/COL itself from C64 $7530
  (mapped onto FBUF by maptab).
Status: title, game-variation menus, level intro and the first level screen (with pads, fuel gauge, score, clock) render correctly. Missing: hardware sprites (taxi, passenger, hazards, explosion),
software collision, sound/music, the MUSE logo (to be drawn straight into the background instead of sprites), hiscore storage, other resources (instructions, ending) - all of these are done now, see the sections below (this paragraph is a historical status).

## Status
Done: extractor, charset resampling, analysis, translator for the engine + all 25 hook modules (assembles clean with stubs).
Not done: platform layer (memory map, display, level loader, input, sound), VDP rendering (cell blits, atlas, sprites), software collision, real-BIOS/openMSX runs.
Verification plan: differential test of the translated code against the py65 original (compare VARB/SCR/COL per main-loop iteration, same scripted joystick) before any display work.
Known risks: pointer values stored in tables that are built at run time are not remapped (found only by the differential test); the engine's `$5CBC` area (BONUS counter cell
`EMB 5CBC-5CC0`) is mapped as RAM but its exact layout is unverified; hook code that writes color RAM/charset needs the dirty tracking in the platform.

## Sprites (platform)
* Each C64 slot owns 4 hardware planes; frame records live in bank 8 (`[kind][yoff][48 bytes per plane]`), pointer -> record tables (`ptrmap`, `hazmap`) are in plat2.
  `update_sprites` (called at every frame sync) maps X*3/4+8, Y-51+yoff, uploads a slot's patterns/colours only when its record changes.
* `yoff` (rows) compensates the art files being trimmed at the top (taxi/passenger/hazards lost their first 3-6 empty rows): without it everything floated ~4 lines above the ground.
* The MUSE logo ($DB $DE $DF $E0 $E1) is a bitmap drawn straight into VRAM (muse.inc), redrawn whenever cells were redrawn; no sprites.
* "USE JOYSTICK ..." / "FIRE TO SELECT" strings are blanked in the ROM copy of the C64 image (mkrom.py): joystick port 1 and the cursor keys are always read together.
* Not done: sprite/background priority (C64 $D01B), early-clock for sprites left of the screen, software collision ($D01E/$D01F are still 0: the taxi cannot crash or board yet), sound.

## Glyph conversion rules (tools/glyph6.py = reference, `conv_glyph` in plat2.asm, checked by tools/t6502/test_glyph.py)
* Graphics (tiles, borders, anything with ink in column 0, or narrow ink touching column 7): 8 -> 40 dots (each repeated 5 times), the 3rd of every 4 removed (i % 4 == 2; 40 -> 30), groups of 5 -> 1 dot by majority (30 -> 6; no ties). `RESAMP` = one 256 byte table from `glyph6.area_row`; text-like glyphs keep the column merging below; hand-drawn overrides (glyph6_override.txt) are not affected.
* Text-like glyphs (column 0 empty): ink columns merged (identical neighbours nearest the centre first) to <= 5 wide, centred when narrower; a 2-dot stem in a 4-wide glyph (I, 1) becomes 1 dot.
* Inverse-video boxes (full frame of ink: the status panel digits): the hole is converted like a text glyph and inverted back.

## Hardware sprite planes (update_sprites)
* Hardware planes are FIXED per C64 slot (`SLOTBASE`/`SLOTCAP` in plat2.asm: slots 0 and 2 four planes, the others two; the status panel indicators are planes 20, 21). All shown patterns are resident in the sprite pattern table (numbers 0-7 explosion windows, 8.. taxi / walkers / star, 37.. the hazard set of the level, 62/63 panel); a frame is the pattern number in the attribute table. The line colours are per plane: rewritten only when the colour id of the image on the plane changes (`PCOL`); hazards take the colour of their C64 slot (`$D027 + slot`, colour id 0C0h + MSX colour).
* Multicolor hazards (levels C and K set `$D01C` = $FF; the ambulance of Y has its own art): art/hazards_mc.txt (tools/build_mchaz.py writes the auto draft once, hand-editable; Y = yellow `$D026`, B = slot colour, R = red `$D025`), 16 rows, 2 planes: A = Y + R (solid colour entry 1, id 0C1h), B = B + R (id 0FDh = colour of the slot with the CC bit, `.rl` in update_sprites / `pcol_chk` ids 0D0h+colour), overlap entry 1 | 2 = 3 = red.  A slot colour other than blue (C: slots 5, 6 green) shows the red dots in that colour.  Pattern budget: a set of C / K has 17 patterns (patterns <= 4 dots apart are shared, mkrom), so the barrier glyph now has 4 shape pairs (GATE_PAT = 54) instead of 6.
* VDP facts found the hard way: R#5 must be 0xEF (bits 1-0 = 1), with 0xEC the colour table of plane N is the one of plane N mod 8; a plane with an all transparent colour table makes the VDP skip the planes after it (hidden planes keep an all colour 1 table); a Y of 216 ends the list (moved to 217).
* The level change scene (stars in the slots 0-6, taxi in slot 7) is detected by `update_sprites`: the taxi gets the planes of hardware slot 0, the stars slots 1-7, and it has no collisions.
* Record kind: bits 0-3 = planes used, bit 7 = second plane pair 16 dots to the right instead of 16 lines down (thrust puff on the right, frames $D1 $D2 $D5).
* Thrust flames are C64 sprite slot 2, pointers $D1-$D8 chosen by the joystick direction (table at $6DB0), toggled every other frame.
* VDP facts: the VRAM address counter carries into R#14 when it passes a 16 KB boundary: writing the last pattern (63, ends at 0x8000) left R#14 = 2, and the following colour table write landed in page 1 (0xB550: a dotted red line in the VRAM viewer, and plane 21 never got its colour). `pnl_up` sets R#14 = 1 again before the colour table; `tools/vramdump.tcl` dumps page 1 (it must stay all zero), `tools/vwatch.tcl` logs data writes made while R#14 = 2/3.
* Software collision: see `src/collide.asm` (header comment) and `tools/t6502/test_collide.py`.

## Cell drawing and page mode (plat2.asm draw_cell)
* Cells are never drawn pixel by pixel in the game: (char, colour) images live in an atlas in the undisplayed lines 212..243 of VRAM page 2 (128 direct-mapped slots, 6x8 dots each, tags in `TAGS`), a cell is an HMMM copy of its slot. A changed glyph invalidates its slots (`atlas_inval`).
* Dirty cells are collected in `DIRTYMAP` (bitmap, 1000 bits); `flush_dirty` walks the bitmap with a budget (150 cells per frame sync, unlimited after a full redraw).
* Page mode (`pages_on`): for levels that fill the screen with the animated glyph $67 (TELEPORTS, level W) the screen is kept in display pages 0..pg_n-1 (pg_n = 3 now; pages 0..3 are all free for display), the glyph in 3 phases (tools/mkrom.py gen_animphase: the 4 phase / 4 dot period pattern becomes 3 phases / 3 dots in 6 dot cells), and the ISR flips R#2 every 3 frames. The engine's writes to CHR $67 are ignored for display (`chr_flag`). Decided when the screen is redrawn completely (`pages_decide`, needs `pages_arm` set by load_level).
* The title logo animates glyph $84 (103 cells, 6 step cycle over 4 shapes) with the same redraw cost problem; left for later (idea: SCREEN 4 with swappable pattern generator tables).
* ELECTROIDS (level B, index 1) also uses page mode: conveyor glyph $7C = 3 phases of 2 dots (pages flip every 6 frames); each conveyor row is ONE colour, taken from a rotating palette entry (rows -> palette entries 10 12 13 15, unused in that level; `pal_step` in the ISR steps them through the rainbow every flip, `pal_restore` puts them back when page mode ends). The level's shifting of colour RAM is ignored for cells showing the glyph (`dirty_hl`), cells that already show it in all 3 pages are not redrawn (`ANIMMAP`).
* PLAT_STACK moved to F380 (BIOS work area starts there); F200..F27C = ANIMMAP.

## Sound (bank 10, src/snd.asm)
* The engine writes the SID registers into the shadow block `SID`. `snd_update` (called once per frame sync of the engine, `plat_wait_vblank` -> `snd_far`) turns the 3 SID voices into the 3 PSG channels: gate edge -> software ADSR envelope (levels per frame from the SID attack/decay tables) -> PSG volume x master volume, 16 bit frequency -> tone period (1905600 / f), noise waveform -> PSG noise (period/64), the other waveforms are square, filter and pulse width are ignored.
* Music: the SID music driver ($C000-$CFFF) is NOT run. `tools/render_music.py` runs it in py65 for the 8 songs and records the SID register changes per jiffy tick; `gen_music` (mkrom) turns them into event streams (dt, reg, value) in `src/musicdata.inc` (about 1.5 k events). `snd_play` / `mus_step` replay them into the SID shadow at 50 ticks/s (5 ticks per 6 frames on 60 Hz). The engine's music calls (`music_play`, `music_play_sel`, `plat_stop_music`, `plat_wait_song`) are in core.asm.
* Timing: a record fires `dt` ticks after the previous one (`ret nz` after the `dec` of `mus_cnt` in `mus_step`; dt = 0 fires in the same tick), so every song lasts exactly the 50 Hz ticks of the original (song 5: 732).  Before 2026-11-30 a record fired `dt + 1` ticks after the previous one and the songs played 12-30 % too slowly.
* BGM on the OPLL (YM2413) was tried (SID voices -> OPLL instruments, bank 11, detection of MSX-MUSIC / FM-PAC; commit 178162b, reverted in df3b3db): the automatic conversion sounds worse than the PSG (volumes of the preset instruments differ, no real arrangement); a proper OPLL version needs the songs arranged by hand.
* BGM on the SCC (the cartridge is a KonamiSCC mapper cart with the SCC inside, see "Mapper" below): while a song plays (`snd_playing`) the TONE voices go to the SCC channels 1..3 (`scc_voice`): the SCC period is the PSG period - 1 (both divide 3.58 MHz / 32), the volume is LINEAR (envelope level * master / 15, no `vol_tab`), the waveform follows the SID control register: triangle, sawtooth, pulse (width class 12.5 / 25 / 37.5 / 50 % from the pulse width registers) and pulse AND triangle (`gen_scc_waves` in mkrom.py, `sccwave.inc`, 32 signed bytes each; one waveform upload per frame).  The noise voices and the effects stay on the PSG, the PSG voice of an SCC voice is silent.  The SCC registers appear at 9800h while the bank register of the window 8000h-9FFFh holds 3Fh; the sound code runs in that window, so `scc_flush` (a RAM routine at `scc_code` = DC50h + 50, DC4C..DCFF are free after the boot) writes 3Fh to 9000h, uploads / writes the registers and puts the sound bank back.  `snd_init` checks that the wave RAM reads back (`scc_ok`; a plain Konami mapper has no SCC and everything stays on the PSG).  The speech stays on the PSG.  Test: `tools/sccend.tcl`, `tools/sccchk.tcl`, `tools/playsong.tcl` (a recording of song 5 shows the PSG pitches).
* Timing is frame sync driven (one tick source per `plat_wait_vblank` call), not interrupt driven: interrupts only run while frame_sync waits, so an ISR would lose ticks when the game loop is slow. The music therefore slows down with the game.
* Speech: the 15 words of TAXI_VOC (letters H T P U ! ? and the digits) are copied as they are (`gen_voice`, `voicedata.inc`): run lengths of a 1 bit pulse train (N = N * 27 us, $FE = sync to the frame, $FF = end). `speak_word` plays them blocking, interrupts off, on PSG channel A (tone and noise off, the volume register toggles 0 / 15), timing by a counted delay loop (about 99 T states per unit) and the 728 units per frame the C64 counted between sync markers.

## Hiscores, instructions, ending, demos

- Hiscores: the 250 byte table (C64 $4A89) is kept in the cartridge SRAM (ROM type ASCII16SRAM2, SRAM bank selected by writing $10 to the page 2 register): signature 'TXH1' + table + checksum; `hs_load` (on LOAD "HISCORES/TAXI") / `save_file` (SAVE "@:HISCORES/TAXI") in plat2, `sram_ldir` in the core.
- Instructions screen (VIC_MEMPTR $F6): `inst_check` (frame_sync) loads TAXI_INST into FBUF, `draw_cell` takes the screen codes from there, backdrop = light grey, colour 0 text = palette entry 14 (black).
- Lazy file areas (mapp, MAPD $FE): title $90-$97, logo $C6-$CD, ending $17-$1F (the ending is a recorded joystick playback read from $1770; its last page lives in DQ, the dirty queue was reduced to a counter) and demo $09-$0B (DEMO/H M S T copied to FBUF+2 by `demo_load`; the first 16 bytes of the ending / demo are in LD1 / LD0).  `file_map` in plat2 does the mapping.

### Level cheat (testing)

Hold **CTRL + a letter key A..Y** (CTRL so that joystick buttons mapped to letters cannot trigger it) (level A = 0 ... Y = 24) while a level loads and `cheat_lv` (plat2, called first thing in `load_level`) loads that level instead of the one the engine asked for: hold the letter and press fire through the menus until the game starts. `tools/cheatchk.tcl` (env `CHEAT_ROW`, `CHEAT_BIT` = openMSX key matrix row and mask) logs `curlevel` to check it; `force_level.py` is no longer needed.
Hold **CTRL + Z** (the one unused letter) while a level loads (the game start included) and `cheat_lv` sets `cheat_end`; the MAIN_LOOP patch at $5F40 (tz80.py) then jumps to BONUS_SCREEN ($5A67), i.e. the ending, as soon as the level runs (not during a demo: `LEVEL_INTRO_FLAG` = 1). The level counter / game mode checks of EXIT_DISPATCH are bypassed, so this works in every game mode. `tools/ctrlz.tcl` runs it; `tools/endjump.tcl` (env `CNT`, `MODE`, `SHOTS`) jumps to EXIT_DISPATCH at a given level counter instead (the addresses `l_5F40` / `l_5A11` come from build/engine.sym and change with the engine code).

## Ending (BONUS_SCREEN, $5A67)
* Sequence: landing, "Shift Over", taxi bonus count (`TAXI_BONUS_COUNTDOWN`), the taxi drives away (frames $E2-$E8), ending song 5 (`plat_wait_song`, about 20 s, silent before), then the hiscore name entry and the title.
* The taxi-away frames $E2-$E8 (multicolour, shrinking into the distance) are converted like the walkers (x0.8, Y/B/R planes, `build_sprites` in mkrom.py) but are DYNAMIC records (uploaded into the explosion windows 0..7 when shown): the resident pattern table has no room left for 14 more patterns (the largest hazard set, F, ends at pattern 62).
* `plat_wait_song` (A = song) starts the song and then waits for `snd_playing`; before it only waited, so the song 5 / game over / other waits were silent.
* RAM layout (plat_equ.inc): `DIRTYMAP` $DD00, `CHRFLAG` $DE00, `FBUF` $DF00 (2 KB), `DQ` $E700 (directly behind FBUF: the ending file's last page $1F and the hiscore table live there), `CH6` $E800 (must be 2 KB aligned: the collision code relies on it), `SPRRAM` $F000 = PLAT_END.
* While the ending file is loaded (`fbuf_id` = 4) the dirty queue is pinned off (`dq_n` = DQ_SIZE, `dq_full` = 1: the bitmap path) so that it does not overwrite DQ; `flush_dirty` re-pins it.
* `pal_restore` (page mode off) also puts the black palette entry of the background-colour trick back (`bg_c64`: entry 0 = the C64 background colour, the entry of that colour = black), otherwise the black hiscore entry text vanishes.
* `PRINT_STRING_XY` stops at codes < 6 or >= $86 like the original (CMP #6 / BPL); the EMB copy of the hiscore text ($4A89-$4BA2) includes its terminators.

## Display adjustments
* The 240 dot game screen is right-aligned in the 256 dot MSX screen with R#18 = 7 (horizontal adjust, the largest left shift the VDP allows is 7 dots); the left 16 dots are the margin (celltab `8 + cx*3`, XTAB `+ 16`), sprites with x > 240 are hidden (XTAB 255).
* Title: the credit line ("MSX2 Conversion ...", blue) is moved 3 dots right by `title_shift` (plat2) after the gaps are drawn.
* Snowflake hazards (art/hazards.txt P0-P2, tools/flake.py) have a centre dot, arms from step 2.

## ROM layout: 128 KB (8 banks of 16 KB)
| bank | content |
|---|---|
| 0 | core (page 1, fixed) |
| 1 | engine (`BANK_ENGINE`) |
| 2 | the hook modules (`BANK_HOOKS`, 8000h..) and, from A000h (`SPR_OFF`), the sprite patterns (`BANK_SPR` = 2) |
| 3 | plat2 (`BANK_PLAT2`) |
| 4 | sound (`BANK_SND`) |
| 5, 6 | levels (LZSS, `BANK_LEVELS`) |
| 7 | the collision tables + code (`BANK_COLL`, 8000h..) and, from A000h (`DATA_OFF`), the resource files (`BANK_DATA0` = 7) |
* mkrom.py asserts that the hook modules fit before `SPR_OFF` and the collision bank before `DATA_OFF`; bank 7 is nearly full (about 900 bytes free), bank 2 about 2 KB.
* The resource files (charset, title, logo, instructions, ending, the 4 demos) are LZSS streams: 10,703 -> 7,154 bytes.  Directory at `DATA_DIR` (A000h): 4 bytes per file (stream address, raw length), then `DATA_HEADS`: 16 raw bytes of the start of the files 4..8 (the ending and the demos: the engine reads their first bytes directly, `end_init` / `demo_load`).  `file_load`, `demo_fetch` and `chr_init` decode with `lz_decode`; the ending is one stream decoded to FBUF + 70h and runs on into DQ (directly behind FBUF).
* Checked in openMSX: title, instructions, high scores (FM-PAC), all 25 levels (screen + colour data equal the files), sprites and collision (crash), the ending with the name entry, song 5 on the SCC.

## Level data compression (LZSS)
* The level records are LZSS streams (`lzss` in tools/mkrom.py, decoder `lz_decode` in core.asm; before: RLE, `rle_decode`): two streams per level, screen codes + colours (2000 bytes -> FBUF) and params + hook module (1000 bytes -> LVP).  43,978 -> 29,199 bytes for the 25 levels (the 2 level banks 5, 6 hold 15.9 + 13.4 KB).
* Format: groups of 8 items behind a flag byte (MSB first, 1 = literal byte, 0 = match); a match is 2 bytes: offset low byte, then (offset high nibble << 4) | (length - 3), offset 1..4095 back, length 3..18; a match with offset 0 ends the stream.  The decoder returns HL = after the stream (the second stream follows the first).
* Checked: the Python decoder (`unlzss`) round-trips all 50 streams; in openMSX the screen + colour data of all 25 levels equals the data of the RLE ROM (level U: the `LEVEL_FIXES` cell), and `lz_decode` called on the second stream of each level gives exactly params + hook module (`tools/lzcall.tcl`).  `load_level` takes 63 ms instead of 48 ms (`tools/lvcheck.tcl`, a bp on `load_level` / its `ret`).

## Mapper (KonamiSCC) and high scores in the FM-PAC
* ROM type KonamiSCC (openMSX `-romtype KonamiSCC`, no extension needed): four 8 KB windows, bank registers at 5000h / 7000h / 9000h / B000h.  The ROM image is the same 16 KB banks as before: page 1 (4000h-7FFFh) = the 8 KB banks 0, 1 = our core, never switched (`BANK_REG_4` / `BANK_REG_6` are set once at boot); page 2 = our 16 KB bank n = the 8 KB banks 2n (`BANK_REG_8`) and 2n + 1 (`BANK_REG_A`): `setbank_p2` (core, 11 bytes, keeps A and the flags) does both writes, every former `ld (BANK_REG_P2),a` is a `call setbank_p2`.  The value 3Fh in a bank register selects the SCC: never used as a bank number (the ROM has 32 banks of 8 KB).
* There is no SRAM any more.  The high score table (EMB4, 250 bytes) is kept in the SRAM of an FM-PAC (`hs_load` when the engine loads HISCORES/TAXI, `save_file` for its SAVE): `pac_foreach` searches every slot (secondary slots too) for an FM-PAC ("PAC2OPLL" at 4018h with RDSLT), the SRAM (4000h-5FFFh) is opened with 4Dh / 69h at 5FFEh / 5FFFh and accessed byte by byte with RDSLT / WRSLT (page 1 is our core), then closed again.  Our record is 255 bytes at the start of a 256 byte block (1..31; block 0 holds the "PAC2 BACKUP DATA" header): 'TXH1', the table, a checksum.  Load = the first block with the signature and a valid checksum; save = that block, else the first completely blank block (a blank PAC SRAM is filled with FFh, told by the author; only a block that is FFh in all its 256 bytes is blank: a block with foreign data anywhere in it is skipped, tested with a PAC image that had data at offset 200 of block 1); blocks 1..30 only (the SRAM is 1FFEh bytes, 5FFEh / 5FFFh are the lock registers); other data is never touched.  Without an FM-PAC the table of the disk image is used and nothing is saved.  (The record layout is our own: it is not the format of other programs' PAC data.)
* Test: `-romtype KonamiSCC -ext fmpac`; the SRAM file is `Documents/openMSX/persistent/fmpac/untitled1/fmpac.pac` (a record `TXH1` at 0x110 after the first save); `tools/endkeys.tcl` types a name at the ending's high score entry.

## Hand drawn glyphs
* `art/glyph6_override.txt` (code + 8 rows of 6 characters, `#` = ink) replaces the automatic 8 -> 6 conversion of single glyph codes: `tools/mkrom.py` writes `src/glyphovr.inc` (`ovr_tab`), `plat2.asm` applies it after the initial conversion of the charset and after every single glyph conversion (`ovr_one`). Used for the soldier of level Y: the chest `$ED` carries a 5x5 iron cross enclosed by red (the original emblem is a swastika), `$F7` is the right arm.

## Testing notes
* Glyphs with codes $E0..$FF (the soldier of level Y, ...) are converted by the graphics rules (`conv_gfx`), never by the text merge: ink that fits into 6 dots is cut out of the 8 dots unchanged (columns 1..6, else 0..5, else 2..7), 7 or 8 columns of ink are merged pairwise (cheapest pair, as the text rule but down to 6 instead of 5 dots). The PSG volume of a SID envelope level goes through `vol_tab` (round(15 * sqrt(level / 15))), not linearly.
* The openMSX user data used by the scripts (`OPENMSX_USER_DATA=.../_a2sabotage/msx2/build/ud`) stores `master_volume 0`: pass `-command "set master_volume 80"` to hear anything. Run only ONE instance with sound at a time.
* Run long scenarios (the ending takes about 130 s emulated) in the background; screenshots per level: `tools/lvshots.sh`.
* Frame rate: the engine loop waits two VBLANKs per iteration, so the game logic runs at 30 fps on a 60 Hz VDP and 25 fps on 50 Hz (like the C64 NTSC / PAL); `pal_pal` selects the music tick rate.

## Keys (MSX)
* Taxi: joystick or cursor keys, fire button or SPACE (landing gear). **F1** = pause / resume (patch at `$4FCB`, `plat_pause_poll`; the C64 used SHIFT / SHIFT LOCK). **ESC** = abort the game (`k_stop`; the C64 RUN/STOP). **F5** on the instructions screen = clear the high scores (the C64 F8, `gk_tab` -> `$8C`).
* F5: the patch at `$4FC8` sets `hs_erase` before the engine's `JMP $4E11` (table reset + SAVE); `save_file` then blanks every `TXH1` block of every FM-PAC (256 x FFh) instead of writing, and forgets the remembered block, so the next save searches the SRAM again (own block, else the first blank one). The instructions text (`INST_ROWS` in mkrom.py) was rewritten for these keys and the PAC SRAM.
* F1 gives audible feedback: a ding-dong bell on PSG channel C (`bell_step` in snd.asm, 24 frames, started by `plat_pause_poll`; `tools/bell.tcl` samples the PSG registers).
* Test cheat: while paused, type **L O C U S**: the pause ends and the level is left as if the taxi had flown out through the top (`locus_poll` in core.asm, patch at `$6BE7`, flag `cheat_next`). On the warp screen CTRL + A..Y still jump to a level. Tools: `tools/instkeys.tcl`, `tools/gamekeys.tcl` (`EXTRA="-ext fmpac"` for `run.sh`).
