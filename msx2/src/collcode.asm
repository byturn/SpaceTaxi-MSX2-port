; software collision, the computation (lives in bank COLL together with its tables; the wrappers in the core switch the bank and call it, see collide.asm)
        include "plat_equ.inc"
        include "collmap.inc"
        DEVICE NOSLOT64K
        include "collorg.inc"
        org COLL_ORG
; ---- the shapes are the 16 dot wide row masks of the hardware sprite patterns (tools/mkrom.py build_sprites, bank COLL): [rows][yoff][2 bytes per row, MSB = left dot]
; positions are in dots of the 240 dot screen: x relative to the cell grid, y = screen line (the sprite's top line = Y - 50 + yoff); a background cell is 6 x 8 dots (CH6)
cv_col0         equ tmp0                ; first cell column under the sprite (signed byte)
cv_yoff         equ tmp0 + 1
cv_pi           equ tmp0 + 2            ; cv_ss: row pointers of the two shapes, their row counts
cv_pj           equ tmp0 + 4
cv_ni           equ tmp0 + 6
cv_nj           equ tmp0 + 7
cv_line         equ cv_dx               ; word: screen line of the shape row being tested
cv_rowp         equ cv_dy               ; word: its row mask
cv_cellp        equ cv_cell             ; word: address of the first cell of the band in SCR
cv_gr           equ cv_yy               ; glyph row of the line
cv_nrows        equ cv_r
cv_flags        equ cv_k                ; cells of the band (bit k = column col0 + k) that can be hit
cv_off          equ cv_j                ; dot offset inside the first cell

; ---- cv_gather: fill CVT from the VIC shadow ([0] active, [1,2] x dots, [3,4] top line, [5,6] shape)
cv_gather:
        ld ix,CVT
        ld b,0
.s:     ld (ix+0),0
        ld h,CBIT >> 8          ; CBIT is page aligned: HL = the bit of the sprite
        ld l,b
        ld a,(VIC + 0x15)
        and (hl)
        jp z,.next
        ld hl,SCR + 0x3F8       ; sprite pointer -> shape
        ld e,b
        ld d,0
        add hl,de
        ld a,(hl)
        cp 0x80
        jr c,.nrm
        cp 0x90
        jr nc,.nrm
        sub 0x80                ; hazard pointer: frame index in the level's set
        ld c,a
        ld a,(spr_set)
        or a
        jp z,.next
        dec a
        add a,a
        add a,a
        add a,a
        add a,a
        add a,c
        ld l,a
        ld h,0
        add hl,hl
        ld de,hazcol
        add hl,de
        jr .have
.nrm:   ld l,a
        ld h,0
        add hl,hl
        ld de,ptrcol
        add hl,de
.have:  ld e,(hl)
        inc hl
        ld d,(hl)
        ld a,d
        or e
        jp z,.next
        ld (ix+5),e
        ld (ix+6),d
        inc de
        ld a,(de)
        ld (cv_yoff),a
        ld a,b                  ; X (9 bits) and Y
        add a,a
        ld e,a
        ld d,0
        ld hl,VIC
        add hl,de
        ld e,(hl)
        inc hl
        ld c,(hl)               ; C = Y
        ld h,CBIT >> 8
        ld l,b
        ld a,(VIC + 0x10)
        and (hl)
        ld d,0
        jr z,.nm
        inc d
.nm:    ld hl,-24
        add hl,de               ; HL = X - 24
        ld d,h
        ld e,l
        sra d
        rr e
        sra d
        rr e
        or a
        sbc hl,de               ; * 3/4: the x of the 240 dot screen
        bit 7,h
        jr nz,.xo
        ld a,h
        or a
        jp nz,.next
        ld a,l
        cp 240
        jp nc,.next             ; off screen
.xo:    ld (ix+1),l
        ld (ix+2),h
        ld l,c
        ld h,0
        ld de,-50
        add hl,de
        ld a,(cv_yoff)
        ld e,a
        ld d,0
        add hl,de
        ld (ix+3),l
        ld (ix+4),h
        ld (ix+0),1
.next:  ld de,8
        add ix,de
        inc b
        ld a,b
        cp 8
        jp nz,.s
        ret

; ---- cv_bg: sprite-background collision bits -> coll_sb
cv_bg:
        xor a
        ld (coll_sb),a
        ld hl,CH6 + 0x20 * 8    ; is the space glyph really blank? then the cells showing it are skipped
        ld b,8
        xor a
.bl:    or (hl)
        inc hl
        djnz .bl
        ld (cv_blk),a           ; 0 = space is blank
        ld ix,CVT
        ld a,1
        ld (cv_i),a             ; current slot bit
.s:     ld a,(ix+0)
        or a
        jr z,.next
        ld a,(cv_i)             ; only the sprites whose bit is wanted (cv_sbm)
        ld hl,cv_sbm
        and (hl)
        jr z,.next
        ld a,(cv_i)
        cp 1
        jr z,.pr
        call cv_approx          ; everything but the taxi: first the cells under the box of the shape (no cell, no hit) ...
        jr z,.next
.pr:    call cv_one             ; ... then dot exact
        jr z,.next
        ld a,(cv_i)
        ld hl,coll_sb
        or (hl)
        ld (hl),a
.next:  ld de,8
        add ix,de
        ld a,(cv_i)
        add a,a
        ld (cv_i),a
        jp nz,.s
        ret

; cv_approx: IX = sprite -> NZ when a cell under the box of the sprite (16 dots wide, the real height of the shape: the empty rows below the art are not stored) is not blank
cv_trim         equ tmp0 + 14           ; 1 = the taxi's shape is trimmed by 2 dots at both ends (demo: the recorded flights graze obstacles by less than the art of the port does)
cv_r0           equ tmp0 + 10
cv_r1           equ tmp0 + 11
cv_c0           equ tmp0 + 12
cv_c1           equ tmp0 + 13
cv_approx:
        ld a,(cv_blk)
        or a
        jp nz,.hit              ; a visible space glyph: every cell counts
        ld l,(ix+5)
        ld h,(ix+6)
        ld e,(hl)               ; rows of the shape
        ld d,0
        ld l,(ix+3)
        ld h,(ix+4)             ; top line
        add hl,de
        dec hl                  ; bottom line
        bit 7,h
        jp nz,.no
        ld a,h
        or a
        jr nz,.cb
        ld a,l
        cp 200
        jr c,.b1
.cb:    ld a,199
.b1:    rrca
        rrca
        rrca
        and 0x1F
        ld (cv_r1),a
        ld l,(ix+3)
        ld h,(ix+4)
        bit 7,h
        jr z,.t1
        xor a
        jr .t2
.t1:    ld a,h
        or a
        jp nz,.no
        ld a,l
        cp 200
        jp nc,.no
        rrca
        rrca
        rrca
        and 0x1F
.t2:    ld (cv_r0),a
        ld l,(ix+1)             ; x (-18..239): first and last cell column from the tables
        ld h,(ix+2)
        ld de,18 + DIV6Q
        add hl,de
        ld a,(hl)
        sub 3
        jp p,.c0
        xor a
.c0:    ld (cv_c0),a
        ld l,(ix+1)
        ld h,(ix+2)
        ld de,33
        add hl,de               ; x + 15 + 18
        ld a,h                  ; at most 257 (the end of the tables)
        or a
        jr z,.in
        dec a
        jr nz,.cl2
        ld a,l
        cp 2
        jr c,.in
.cl2:   ld hl,257
.in:    ld de,DIV6Q
        add hl,de
        ld a,(hl)
        sub 3
        cp 40
        jr c,.c1
        ld a,39
.c1:    ld (cv_c1),a
        ld hl,cv_c0
        sub (hl)
        jp c,.no
        inc a
        ld c,a                  ; columns
        ld a,(cv_r0)
.rl:    ld l,a                  ; HL = SCR + row * 40 + first column
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de
        ld de,SCR
        add hl,de
        ld a,(cv_c0)
        ld e,a
        ld d,0
        add hl,de
        ld b,c
.cl:    ld a,(hl)
        cp 0x20
        jr nz,.hit
        inc hl
        djnz .cl
        ld a,(cv_r0)
        inc a
        ld (cv_r0),a
        ld hl,cv_r1
        cp (hl)
        jr c,.rl
        jr z,.rl
.no:    xor a
        ret
.hit:   ld a,1
        or a
        ret

; cv_one: IX = sprite -> NZ when one of its dots touches a dot of a background glyph.  The shape is walked band by band (cell rows of 8 lines): a band whose cells under the
; sprite are all blank costs nothing per line.
cv_k2           equ tmp0 + 8            ; rows of the shape in the current band
cv_one:
        xor a
        ld (cv_trim),a
        ld a,(cv_i)
        cp 1
        jr nz,.nt
        ld a,(LEVEL_INTRO_FLAG)
        or a
        jr z,.nt
        ld a,1
        ld (cv_trim),a
.nt:    ld l,(ix+5)
        ld h,(ix+6)
        ld a,(hl)
        ld (cv_nrows),a
        inc hl
        inc hl
        ld (cv_rowp),hl
        ld l,(ix+3)
        ld h,(ix+4)
        ld (cv_line),hl
        ld l,(ix+1)             ; x (-18..239): first cell column and dot offset from the tables
        ld h,(ix+2)
        ld de,18 + DIV6Q
        add hl,de
        ld a,(hl)
        sub 3
        ld (cv_col0),a
        ld de,DIV6R - DIV6Q
        add hl,de
        ld a,(hl)
        ld (cv_off),a
.bl:    ld a,(cv_nrows)
        or a
        jp z,.no
        ld hl,(cv_line)
        bit 7,h
        jr z,.pos
        ld a,l                  ; above the screen: skip -line rows
        neg
        ld b,a
        ld a,(cv_nrows)
        sub b
        jp z,.no
        jp c,.no
        ld (cv_nrows),a
        ld a,b
        add a,a
        ld e,a
        ld d,0
        ld hl,(cv_rowp)
        add hl,de
        ld (cv_rowp),hl
        ld hl,0
        ld (cv_line),hl
        jp .bl
.pos:   ld a,h
        or a
        jp nz,.no
        ld a,l
        cp 200
        jp nc,.no
        and 7
        ld (cv_gr),a
        ld c,a
        ld a,8
        sub c
        ld c,a                  ; rows left in this cell row
        ld a,(cv_nrows)
        cp c
        jr nc,.kk
        ld c,a
.kk:    ld a,c
        ld (cv_k2),a
        ld a,l
        rrca
        rrca
        rrca
        and 0x1F
        ld b,a                  ; cell row
        call cv_bandflags
        ld a,(cv_flags)
        or a
        jr z,.adv
        ld a,(cv_k2)
        ld b,a
.rw:    push bc
        call cv_row
        pop bc
        jp nz,.hit
        ld hl,(cv_rowp)
        inc hl
        inc hl
        ld (cv_rowp),hl
        ld hl,(cv_line)
        inc hl
        ld (cv_line),hl
        ld hl,cv_gr
        inc (hl)
        ld hl,cv_nrows
        dec (hl)
        djnz .rw
        jp .bl
.adv:   ld a,(cv_k2)            ; nothing to hit in this cell row: skip its rows
        ld c,a
        ld b,0
        ld hl,(cv_line)
        add hl,bc
        ld (cv_line),hl
        ld hl,(cv_rowp)
        add hl,bc
        add hl,bc
        ld (cv_rowp),hl
        ld a,(cv_nrows)
        sub c
        ld (cv_nrows),a
        jp .bl
.no:    xor a
        ret
.hit:   ld a,1
        or a
        ret

; cv_row: the row mask at cv_rowp against the cells of the band (cv_flags, glyph row pointers gp, glyph row cv_gr) -> NZ on a hit
cv_row: ld hl,(cv_rowp)         ; row mask -> 24 dot window (W2 W1 W0) shifted by the offset in the cell
        ld b,(hl)
        inc hl
        ld c,(hl)
        ld a,(cv_trim)
        or a
        jr z,.nt
        ld a,b
        and 0x3F
        ld b,a
        ld a,c
        and 0xFC
        ld c,a
.nt:
        ld a,b
        or c
        ret z                   ; an empty row
        ld d,0
        ld a,(cv_off)
        or a
        jr z,.ns
        dec a                   ; the window (b c d) = the 16 bit mask shifted right by cv_off dots: byte tables (page pair of the shift)
        add a,a
        add a,SHT >> 8
        ld h,a
        ld l,b
        ld a,(hl)               ; b >> k
        ld e,a
        inc h
        ld a,(hl)               ; b << (8 - k)
        ld d,a
        ld l,c
        ld a,(hl)               ; c << (8 - k) = the new low byte
        ld b,a
        dec h
        ld a,(hl)               ; c >> k
        or d
        ld c,a
        ld d,b
        ld b,e
.ns:    ld a,b                  ; the 6 dots of the cells (bits 7-2)
        and 0xFC
        ld (rowA),a
        ld a,b
        rrca
        rrca
        and 0xC0
        ld e,a
        ld a,c
        srl a
        srl a
        and 0x3C
        or e
        ld (rowA + 1),a
        ld a,c
        rlca
        rlca
        rlca
        rlca
        and 0xF0
        ld e,a
        ld a,d
        rrca
        rrca
        rrca
        rrca
        and 0x0C
        or e
        ld (rowA + 2),a
        ld a,d
        add a,a
        add a,a
        ld (rowA + 3),a
        ld a,(cv_flags)
        ld e,a
        ld a,(cv_gr)
        ld d,a                  ; D = glyph row (IX must stay intact: it walks the sprite table of cv_bg)
        ld iy,gp
        bit 0,e
        jr z,.c1
        ld l,(iy+0)
        ld h,(iy+1)
        ld a,d
        or l
        ld l,a
        ld a,(rowA)
        and (hl)
        ret nz
.c1:    bit 1,e
        jr z,.c2
        ld l,(iy+2)
        ld h,(iy+3)
        ld a,d
        or l
        ld l,a
        ld a,(rowA + 1)
        and (hl)
        ret nz
.c2:    bit 2,e
        jr z,.c3
        ld l,(iy+4)
        ld h,(iy+5)
        ld a,d
        or l
        ld l,a
        ld a,(rowA + 2)
        and (hl)
        ret nz
.c3:    bit 3,e
        ret z
        ld l,(iy+6)
        ld h,(iy+7)
        ld a,d
        or l
        ld l,a
        ld a,(rowA + 3)
        and (hl)
        ret

; cv_bandflags: B = cell row -> cv_cellp = address of the cell under the left end of the sprite, cv_flags = the 4 cells that can be hit (inside the screen, not blank),
; gp = the address of the glyph rows (CH6 + char * 8, a multiple of 8) of those cells
gp              equ gsrc                ; 4 words (free while the collision is computed)
cv_bandflags:
        ld l,b
        ld h,0
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de
        add hl,hl
        add hl,hl
        add hl,hl               ; * 40
        ld de,SCR
        add hl,de
        ld a,(cv_col0)
        ld e,a
        ld d,0
        bit 7,e
        jr z,.p
        dec d
.p:     add hl,de
        ld (cv_cellp),hl
        ld a,(cv_col0)
        ld c,a
        ld b,4
        ld d,0
        ld e,1
        ld iy,gp
.c:     ld a,c
        cp 40
        jr nc,.nx               ; column outside the screen (negative columns are >= 128)
        ld a,(hl)
        cp 0x20
        jr nz,.yes
        ld a,(cv_blk)
        or a
        jr z,.nx
        ld a,0x20
.yes:   push hl
        push de
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,CH6
        add hl,de
        ld (iy+0),l
        ld (iy+1),h
        pop de
        pop hl
        ld a,d
        or e
        ld d,a
.nx:    inc hl
        inc iy
        inc iy
        inc c
        sla e
        djnz .c
        ld a,d
        ld (cv_flags),a
        ret

; ---- cv_ss: sprite-sprite collision bits -> coll_ss.  Only the pairs with the taxi (slot 0) are tested: the engine reads bit 0 (the taxi touched something) and the bits of the
; sprites it touched; pairs of two other sprites are not computed
cv_ss:
        xor a
        ld (coll_ss),a
        ld (cv_i),a             ; slot i
.i:     ld a,(cv_i)
        add a,a
        add a,a
        add a,a
        ld e,a
        ld d,0
        ld ix,CVT
        add ix,de
        ld a,(ix+0)
        or a
        jp z,.ni
        ld a,(cv_i)
        inc a
        ld (cv_j),a
.j:     ld a,(cv_j)
        cp 8
        jp nc,.ni
        add a,a
        add a,a
        add a,a
        ld e,a
        ld d,0
        ld iy,CVT
        add iy,de
        ld a,(iy+0)
        or a
        jp z,.nj
        ld l,(iy+1)             ; dx = xj - xi: |dx| < 16
        ld h,(iy+2)
        ld e,(ix+1)
        ld d,(ix+2)
        or a
        sbc hl,de
        ld a,h
        or a
        jr z,.dp
        inc a
        jp nz,.nj
        ld a,l
        cp 0xF1
        jp c,.nj
        jr .dxk
.dp:    ld a,l
        cp 16
        jp nc,.nj
.dxk:   ld (cv_dx),a
        ld l,(iy+3)             ; dy = yj - yi: -32 .. 31
        ld h,(iy+4)
        ld e,(ix+3)
        ld d,(ix+4)
        or a
        sbc hl,de
        ld a,h
        or a
        jr z,.yp
        inc a
        jp nz,.nj
        ld a,l
        cp 0xE0
        jp c,.nj
        jr .yk
.yp:    ld a,l
        cp 32
        jp nc,.nj
.yk:    ld (cv_dy),a
        ld l,(ix+5)             ; the shapes
        ld h,(ix+6)
        ld a,(hl)
        ld (cv_ni),a
        inc hl
        inc hl
        ld (cv_pi),hl
        ld l,(iy+5)
        ld h,(iy+6)
        ld a,(hl)
        ld (cv_nj),a
        inc hl
        inc hl
        ld (cv_pj),hl
        ld a,(cv_dy)            ; the rows of both shapes that are on the same lines: count in B
        bit 7,a
        jr nz,.neg
        ld c,a
        ld a,(cv_ni)
        sub c
        jp z,.nj
        jp c,.nj
        ld b,a
        ld a,(cv_nj)
        cp b
        jr nc,.c1
        ld b,a
.c1:    ld a,c                  ; shape i starts at its row dy
        add a,a
        ld e,a
        ld d,0
        ld hl,(cv_pi)
        add hl,de
        ld (cv_pi),hl
        jr .go
.neg:   neg
        ld c,a                  ; shape j starts at its row -dy
        ld a,(cv_nj)
        sub c
        jp z,.nj
        jp c,.nj
        ld b,a
        ld a,(cv_ni)
        cp b
        jr nc,.c2
        ld b,a
.c2:    ld a,c
        add a,a
        ld e,a
        ld d,0
        ld hl,(cv_pj)
        add hl,de
        ld (cv_pj),hl
.go:    ld hl,(cv_pi)
        ld d,(hl)
        inc hl
        ld e,(hl)
        inc hl
        ld (cv_pi),hl           ; DE = row of i
        ld hl,(cv_pj)
        ld a,(hl)
        inc hl
        ld c,(hl)
        inc hl
        ld (cv_pj),hl
        ld h,a
        ld l,c                  ; HL = row of j
        ld a,(cv_dx)            ; align: dx >= 0 -> shift row j right by dx, else row i right by -dx
        bit 7,a
        jr nz,.sa
        or a
        jr z,.cmp
        push bc
        ld b,a
.sj:    srl h
        rr l
        djnz .sj
        pop bc
        jr .cmp
.sa:    neg
        push bc
        ld b,a
.si:    srl d
        rr e
        djnz .si
        pop bc
.cmp:   ld a,h
        and d
        jr nz,.hit
        ld a,l
        and e
        jr nz,.hit
        djnz .go
.nj:    ld a,(cv_j)
        inc a
        ld (cv_j),a
        jp .j
.hit:   ld a,(cv_i)             ; set bits i and j
        ld b,a
        ld a,1
        inc b
.bi:    dec b
        jr z,.bie
        add a,a
        jr .bi
.bie:   ld c,a
        ld a,(cv_j)
        ld b,a
        ld a,1
        inc b
.bj:    dec b
        jr z,.bje
        add a,a
        jr .bj
.bje:   or c
        ld hl,coll_ss
        or (hl)
        ld (hl),a
        jr .nj
.ni:    ret                     ; only the taxi (slot 0) against the others: O(n)

        ASSERT $ <= 0xC000
        SAVEBIN "../build/collcode.bin", COLL_ORG, $ - COLL_ORG
