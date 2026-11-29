proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
set ::last ""
set ::f [open D:/MSX/__work/_spacetaxi/msx2/build/pgvars.txt w]
proc poll {} {
  set s "on=[peek 0xC3FD] arm=[peek 0xC3FE] dirty=[expr {[peek 0xC3F8]+256*[peek 0xC3F9]}] full=[peek 0xC3F7] pend=[peek 0xC3F7]"
  set s "on=[peek 0xC3FD] arm=[peek 0xC3FE] dirty=[expr {[peek 0xC3F8]+256*[peek 0xC3F9]}]"
  if {$s ne $::last} { puts $::f "t=[format %.2f [machine_info time]] $s"; set ::last $s }
  after frame poll
}
after time 26 poll
after time 40 { close $::f; exit }
