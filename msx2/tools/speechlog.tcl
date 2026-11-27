# when does the speech run? logs the PSG mixer/volume registers and the emulated time of every change (fine sampling), T1 T2 -> build/peek.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 22 30 38} { after time $t [list press 8 1 0.4] }
set ::log {}; set ::last ""
proc s {} {
  set v "[format %02X [debug read "PSG regs" 7]] [format %02X [debug read "PSG regs" 8]]"
  if {$v ne $::last} { lappend ::log "[format %.3f [machine_info time]] $v"; set ::last $v }
  after time 0.002 s
}
after time $::env(T1) s
after time $::env(T2) { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
