# Space Taxi MSX2 port - design decisions

Source analysis lives in ../disasm (Ghidra labels, listings, extracted PRGs).

## Display
- SCREEN 5 (256x212, 16 colors, 4 pages). Background = C64 hires text screen, 40x25 cells.
- Cell = 6x8 dots (240 px wide, 8 px margin each side); charset resampled 8->6 (coverage >= 0.5).
- Per-cell foreground color from color RAM, background black. No scrolling: every level is one screen.
- Pages: 0/1 double buffer, 2 clean background, 3 atlases (chars, software sprite frames).
- Game logic stays in C64 coordinates (320x200); convert only when drawing (x*0.75).

## Sprites
- C64 sprite slots 0-2 are MULTICOLOR ($D01C=7; sprite color 6 blue, MC0 $D025=2 red, MC1 $D026=7 yellow); slots 3-7 are hires yellow.
- Taxi (slot 0, 3 colors) = TWO hardware sprites OR-ed (mode 2, 16x16, CC bit): plane A idx1 = yellow, plane B idx2 = blue (+CC),
  overlap = idx1|idx2 = idx3 = red. Palette must hold idx1=yellow, idx2=blue, idx3=red.
  Designed at the full 16 dots wide (x0.8 of the 20-dot C64 art: slightly larger than the x0.75 world scale, by request).
  4 frames (right/left x gear up/down), see art/taxi_right.txt (redrawn per dot like the original $C0/$C1: coupe cabin at the rear, gap,
  engine MUFFLER on the hood (yellow head + blue tip, pipe below), long hood, blue tail, red trim, gear legs with feet; old auto-resample kept as art/taxi_right.c64_resample.txt). Zero VRAM redraw per frame; only 2 attribute writes per loop.
- Passenger (slot 1) = same TWO-plane OR scheme as the taxi (slot 1 uses the same shared colors, so it uses the same palette
  idx1/2/3: no extra palette entries; background may share those indices for its own yellow/blue/red). Supersedes the earlier
  one-plane per-line-color idea (kept as out/walker_perline.png). Frames $C2-$CB (10: walk L/R, wave, alight, fade).
  Design rule: vertical 1:1 (C64 200 lines ~ MSX 212; do NOT scale rows), horizontal ~x0.75-0.8, and colors are free PER DOT
  (the C64 2-dot multicolor pairing is not a constraint on MSX2). $C2-$C7 are hand-drawn at dot level (~8 wide, 10 rows);
  $C8-$CB (dissolve) are point-sampled drafts. 16 wide max: art/walkers.txt (hand-editable) -> tools/build_walkers.py -> out/walker_sprites.bin (10 x 96 bytes).
  $CC-$D0 are explosion frames (24 wide, scattered): still undecided.
- Hazards (C64 slots 3-7, per-level SPRITES_C/E/F/G/K/M/P/R/W/Y; hires, yellow) and explosion (TAXI_SPRI $CC-$D8, multicolor 24x21,
  replaces the taxi/passenger sprites while crashing): same rules (vertical 1:1, horizontal x0.75 capped to 16 wide per set, free dot colors).
  Frame cell = 16 wide x up to 32 tall: a 2nd plane is stacked under rows 16+ only when needed (hazards F0-F12, G0-G2, P1-P6;
  explosion CE-D0). Hazards are mono = palette idx1 (yellow), 1-2 planes; explosion = Y/B/R as OR pairs, up to 4 planes
  (taxi's 2 + passenger's 2, free while crashing). Striped/empty blocks in the SPRITES_* files (C10, E1, F13-14, M1, R3) are level data, skipped.
  Sources art/hazards.txt (61 frames) and art/explosion.txt (13 frames) are auto drafts (tools/build_fx.py) to be hand-refined;
  Explosion $CC-$D0 are hand-drawn per dot (fireball -> hollow fireball -> debris -> sparse -> embers; out/explosion_hand_preview.png),
  all within 16 x 17 so only CE-D0's old extra rows are gone (no 2nd plane needed now); $D1-$D8 sparks stay auto drafts.
  Hazard polish pass (tools/polish_hazards.py, backup of the pre-polish art in art/hazards.auto_backup.txt): E0, M0, R0-R2 balls,
  C5-C9 spinning disc, G0-G2 splat blobs (now plain circle + spatter dots), P0/P1 starburst, F2 star redrawn clean/symmetric.
  Left as auto drafts: C0-C4, F0/F1/F3-F12 (flames/fireworks), G3, K0-K11 trees (already clean), P2-P6, W legs (rows 3+), Y0-Y5, explosion sparks D1-D8.
  W "TAXI" logo letters (rows 0-2 of W0-W3) are hand-drawn per dot (T3 A4 X4 I2 wide, 3 rows; see out/w_logo_preview.png), the legs below stay auto drafts.
  NOTE: art rows may start with '#', only '# ' (hash+space) lines are comments; do NOT run build_fx.py --regen once art is hand-edited (it overwrites art/*.txt); TAXI_SPRI $DB-$E1 (MOUSE letters) and $E2-$E5 (small taxis) not handled yet.
- Levels C and K switch the hazard slots to multicolor ($D01C=$FF): their hazards are Y/B/R two-plane OR pairs (art/hazards_mc.txt), see docs/PORT.md.
- Hardware sprite budget: max 8 per scanline -> taxi 2 + passenger 2 = 4; explosion (24 wide) / hazards (slots 2-7) are wider than 16:
  decide per sprite (2 side-by-side planes or software blit).
- C64 sets VIC sprite priority $FF in play (sprites behind foreground pixels); hardware sprites cannot do that.
  Check where it is visible (overlaps are only on crash frames / decorative cells).
- Collision is done in software against char masks in C64 coordinates (physics identical to original).

## Non-gameplay sprites (TAXI_SPRI $D9-$EC, verified in code)
- $DB,$DE,$DF,$E0,$E1 = "MUSE" (publisher logo): 5 hires 24-wide letters at y=$E2 (bottom), x=$86,$9C,$A2,$BA,$D4 on the title/menu screen
  (init table $4994.., FUN_49BC at $47C4; menu loop FUN_477A, slots 0/1 there are taxi $C1 and waving passenger $C7; out/menu_letters.png).
  Static text: draw as background graphics on MSX2 (no sprites needed).
- $DA = tiny 3-row star/twinkle (hires, yellow): slots 0-6 at the level-intro "CABBIE X" screen (FUN_4523: 7 random twinkles, slot 7 = taxi $C0 at x=$AA, y=$E4).
- $E2-$E8 = ending bonus animation (BONUS phase $5C9F-$5CE7): TAXI_SPRITE starts at $E2 and increments each step to $E9 (stop):
  taxi turning away from the viewer and shrinking into the distance ($E2 right-facing, $E3/$E4 turning, $E5-$E8 shrinking to a dot, multicolor).
  $E9-$EB are leftover/unused debris-like frames, $D9 = a tiny walker figure (use not found in immediate loads).
- All of these are title/intro/ending only, never in the play loop: low priority; convert $E2-$E8 with the same mc pipeline later.

## Frame rate
- Original loop waits two VBLANKs per iteration (25 Hz PAL / 30 Hz NTSC logic). Goal: never drop below that.
- Measured with tools/profile6502.py (py65, real game, KERNAL/CIA stubs, VIC sprite collisions computed from pixel overlap,
  autopilot joystick; PAL 19656 cycles/frame, 39312 per iteration). Level M (random start level) + forced states:
  * flying, crash/explosion (TAXI_FROZEN 1-3), passenger waiting/boarding: median ~2.2-3.1k, p99 ~3.1k, max 5534 cycles (14%).
  * WALK states 0-9 forced one by one (tools/profile_states.py): max 5500 (WALK 2), 5218 (WALK 7), 5024 (WALK 5).
  * 25 levels' hook code (tools/profile_levels.py): median 2603, max 3845 (level E); almost all levels have no-op hooks.
  * Music IRQ ~40 median / 343 max cycles per frame. Level setup ~91k cycles (once per level).
  * NOT exercised: a real pad landing sequence (autopilot kept crashing), speech (blocking, skipped), title/menus.
- Budget on MSX2 (Z80 3.58 MHz): 2 frames = 119k T-states at 60 Hz, 143k at 50 Hz. Even a 10x translation expansion of the
  5.5k worst case (~55k) fits; translation factor itself is not measured yet. The real frame-rate risk is VDP/VRAM work
  (software sprite blits, cell redraws), not CPU. Measure that in openMSX.

## Tools
- tools/build_sprites.py : taxi art (Y/B/R) -> out/taxi_sprites.bin (4 frames x 96 bytes: 2 planes x 32 pattern + 16 color) + preview PNG.
- tools/build_walkers.py : art/walkers.txt (auto-generated draft from $C2-$CB via tools/dump_walkers.py) -> out/walker_sprites.bin + preview.
- tools/build_fx.py : hazards + explosion drafts -> art/hazards.txt, art/explosion.txt -> out/hazard_sprites.bin (96 B/frame), out/explosion_sprites.bin (192 B/frame) + previews; tools/dump_hazards.py = source contact sheet.
- tools/profile6502.py : py65 cycle profiler of the real game (+ profile_states.py forced WALK states, profile_levels.py per-level hooks).
