; ------------------------------------------------------------------------------------------------ software collision (resident, page 1)
; C64 $D01E (sprite-sprite) and $D01F (sprite-background) are computed from the shapes of the sprites as they are SHOWN (the 16 x 16 hardware sprite patterns) and the
; 6 x 8 glyphs of the cells (CH6), in dots of the 240 dot screen.
; The shape data and the computation (src/collcode.asm) live in bank COLL; these wrappers (page 1) switch it into page 2 for the duration of the calculation.
        include "collsyms.inc"
hw_rd_collide_ss:               ; the registers and flags of the translated code are preserved (A = result)
        ex af,af'
        push bc
        push de
        push hl
        push ix
        ld a,(coll_valid)
        or a
        call z,collide_calc
        ld a,(coll_ss)
        ld (cv_res),a
        pop ix
        pop hl
        pop de
        pop bc
        ex af,af'
        ld a,(cv_res)
        ret
hw_rd_collide_sb:
        ex af,af'
        push bc
        push de
        push hl
        push ix
        ld a,(coll_valid)
        or a
        call z,collide_calc
        ld a,(coll_sb)
        ld (cv_res),a
        pop ix
        pop hl
        pop de
        pop bc
        ex af,af'
        ld a,(cv_res)
        ret

collide_calc:
        ld a,(bank2)
        ld (cv_bank),a
        ld a,BANK_COLL
        ld (bank2),a
        ld (BANK_REG_P2),a
        call cv_gather
        call cv_bg
        call cv_ss
cc_end:
        ld a,(cv_bank)
        ld (bank2),a
        ld (BANK_REG_P2),a
        ld a,1
        ld (coll_valid),a
        ret

