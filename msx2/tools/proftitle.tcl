set ::log {}
proc s {} { lappend ::log "[peek 0xC300] [format %04X [reg PC]]"; if {[machine_info time] < 26} { after time 0.0003 s } }
after time 20 s
after time 27 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/prof_T.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
