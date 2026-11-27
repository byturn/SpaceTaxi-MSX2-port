set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]
proc s {} {
  puts $::f [format "%.3f x=%02X p=%02X walk=%02X tmr=%02X rel=%02X frame=%02X" [machine_info time] [peek 0xC102] [peek 0xC7F9] [peek 0xCC63] [peek 0xCC5D] [peek 0xCC5E] [peek 0xCC98]]
  after time 0.02 s
}
after time 29 s
after time 34 { close $::f; exit }
