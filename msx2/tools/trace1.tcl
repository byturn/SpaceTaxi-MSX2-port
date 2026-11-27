set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]
proc s {} {
  puts $::f [format "%.2f en=%02X p0=%02X x0=%02X%02X p1=%02X x1=%02X y1=%02X msb=%02X ptr2=%02X" [machine_info time] [peek 0xC115] [peek 0xC7F8] [peek 0xC110] [peek 0xC100] [peek 0xC7F9] [peek 0xC102] [peek 0xC103] [peek 0xC110] [peek 0xC7FA]]
  after time 0.1 s
}
after time $::env(T1) s
after time $::env(T2) { close $::f; exit }
