# timestamps of the engine's frame syncs while the taxi moves: histogram of the time between two syncs (in 1/60 s units) to build/peek.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 0x40 }
after time 38.5 [list press 8 0x20 0.25]
after time 39.5 [list press 8 0x80 1.2]
after time 41.5 [list press 8 0x20 0.2]
set ::last 0; array set ::h {}
after time 38 { debug set_bp 0x78FA {} { set t [machine_info time]; if {$::last>0} { set d [expr {int(round(($t-$::last)*60))}]; if {![info exists ::h($d)]} {set ::h($d) 0}; incr ::h($d) }; set ::last $t } }
after time 43 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach k [lsort -integer [array names ::h]] { puts $f "$k frames: $::h($k)" }; close $f; exit }
