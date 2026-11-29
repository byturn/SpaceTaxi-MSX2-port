proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
set ::it {}; set ::smp {}
proc s {} { lappend ::smp "[format %.4f [machine_info time]] [peek 0xC300] [format %04X [reg PC]]"; if {[machine_info time] < 46} { after time 0.0004 s } }
after time 40 {
  debug set_bp 0x$::env(ML) {[peek 0xC300]==1} { lappend ::it [format %.4f [machine_info time]] }
  s
}
after time 47 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/tstall_it.txt" w]; foreach l $::it { puts $f $l }; close $f
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/tstall_smp.txt" w]; foreach l $::smp { puts $f $l }; close $f; exit }
