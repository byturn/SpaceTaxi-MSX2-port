proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 18 22 26} { after time $t [list press 8 1 0.4] }
set ::done 0
proc jmp {} {
  if {$::done} return
  if {[peek 0xC300] == 1 && [reg PC] >= 0x8000 && [reg PC] < 0xC000} { set ::done 1; reg PC 0x98EA; return }
  after time 0.002 jmp
}
after time 36 jmp
set ::h [dict create]
set ::n 0
proc samp {} {
  dict incr ::h [format "%04X/%02X" [reg PC] [peek 0xC300]]
  incr ::n
  if {$::n < 4000} { after time 0.0011 samp }
}
after time 75 samp
after time 82 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/pc.txt" w]; dict for {k v} $::h { puts $f "$k $v" }; close $f; exit }
