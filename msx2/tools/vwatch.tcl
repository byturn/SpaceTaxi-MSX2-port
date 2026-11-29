# log the first VRAM data writes (port 0x98) made while R#14 = 2 or 3 (address counter overflowed into page 1)
set ::f [open D:/MSX/__work/_spacetaxi/msx2/build/vwatch.txt w]
set ::n 0
debug set_watchpoint write_io 0x98 {} {
  if {$::n < 40 && [machine_info time] > 40.0} {
    set r [debug read "VDP regs" 14]
    if {$r == 2 || $r == 3} { incr ::n; puts $::f "t=[format %.2f [machine_info time]] R14=$r PC=[format %04X [reg PC]] A=[reg A]" }
  }
}
after time 60 { close $::f; exit }
