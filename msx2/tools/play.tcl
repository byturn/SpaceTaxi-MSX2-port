# press space (fire) at T1 for 0.4 s, optional second press at T2, screenshots at the listed times (env SHOTS="25 40", OUT dir)
set out "D:/MSX/__work/_spacetaxi/msx2/build/shots"
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
set t1 12
if {[info exists ::env(PRESS)]} { set presses $::env(PRESS) } else { set presses "12" }
foreach t $presses { after time $t [list press 8 1 0.4] }
if {[info exists ::env(HOLD)]} { foreach {t row bit dur} $::env(HOLD) { after time $t [list press $row $bit $dur] } }
set n 0
if {[info exists ::env(SHOTS)]} { set shots $::env(SHOTS) } else { set shots "30" }
foreach t $shots { after time $t [list screenshot "$out/s_$t.png"] }
set last [lindex $shots end]
after time [expr {$last + 1}] { exit }
