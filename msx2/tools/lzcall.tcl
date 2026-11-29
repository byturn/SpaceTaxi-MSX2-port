# at MAIN_LOOP call lz_decode (A = BANK, HL = ADDR, DE = DEST) with the return address = MAIN_LOOP; the second hit of the breakpoint is that return: dump LEN bytes at DEST -> build/lzc_<LV>.bin
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
proc dump {name addr n} { set f [open $name wb]; fconfigure $f -translation binary; set s ""; for {set i 0} {$i < $n} {incr i} { append s [binary format c [peek [expr {$addr+$i}]]] }; puts -nonewline $f $s; close $f }
set ::stage 0
after time 33 {
  debug set_bp $::env(ML) {} {
    if {$::stage == 0} {
      set ::stage 1
      set sp [expr {[reg SP] - 2}]
      poke $sp [expr {$::env(ML) & 255}]
      poke [expr {$sp + 1}] [expr {($::env(ML) >> 8) & 255}]
      reg SP $sp
      reg A $::env(BANK)
      reg HL $::env(ADDR)
      reg DE $::env(DEST)
      reg PC $::env(LZ)
    } elseif {$::stage == 1} {
      set ::stage 2
      dump D:/MSX/__work/_spacetaxi/msx2/build/lzc_$::env(LV).bin $::env(DEST) $::env(LEN)
      set f [open D:/MSX/__work/_spacetaxi/msx2/build/lzc_$::env(LV).ret w]; puts $f "HL=[reg HL] DE=[reg DE]"; close $f
    }
  }
}
after time 36 exit
