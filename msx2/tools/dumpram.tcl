# dump SCR COL CHR CH6 at each time in env AT into build/ram_<name>_<t>.bin; env PRESS taps fire
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
if {[info exists ::env(PRESS)]} { foreach t $::env(PRESS) { after time $t [list press 8 1 0.4] } }
foreach at $::env(AT) {
  after time $at [list apply {{at} {
    foreach {name addr len} {scr 0xC400 1000 col 0xC800 1000 chr 0xD200 2048 ch6 0xE000 2048} {
      set f [open "D:/MSX/__work/_spacetaxi/msx2/build/ram_${name}_$at.bin" wb]
      fconfigure $f -translation binary
      puts -nonewline $f [debug read_block memory $addr $len]
      close $f
    }
  }} $at]
}
after time [expr {[lindex $::env(AT) end] + 1}] { exit }
