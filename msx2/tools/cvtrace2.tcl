proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 3 8]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 3 8 }
set ::done 0
proc trace {} {
  if {$::done} return
  if {[peek 0xC3E0]!=8 || [peek 0xC3A9] < 218} return
  set ::done 1
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/cvtrace2.txt" w]
  puts $f "IX=[format %04X [reg IX]] bytes=[format %02X [peek [reg IX]]] ... slot3: [peek 0xC3A8] [peek 0xC3A9] [peek 0xC3AA] [peek 0xC3AB] [peek 0xC3AC] [peek 0xC3AD] [peek 0xC3AE] shape rows=[peek [expr {[peek 0xC3AD]+256*[peek 0xC3AE]}]]"
  for {set i 0} {$i<400} {incr i} { puts $f "[format %04X [reg PC]] A=[format %02X [reg A]] HL=[format %04X [reg HL]] DE=[format %04X [reg DE]]"; debug step }
  close $f; exit }
after time 41 { debug set_bp 0x8FF2 {[peek 0xC300]==9} {trace} }
after time 50 exit
