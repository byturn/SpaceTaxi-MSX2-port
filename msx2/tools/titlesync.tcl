set ::log {}
proc lg {name} { lappend ::log "[format %.4f [machine_info time]] $name" }
proc b {addr name} { debug set_bp $addr {[peek 0xC300]==3} "lg $name" }
after time 19.5 { b 0x8246 S; b 0x90E8 spr; b 0x8A90 chr; b 0x8973 wave; b 0x8547 flush; b 0x93C8 end }
after time 20.5 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/titlesync.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
