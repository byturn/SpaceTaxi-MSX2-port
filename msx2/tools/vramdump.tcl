# no input (attract mode): dump VRAM 0x8000..0xFFFF at the given times -> build/vram_<t>.bin
proc dumpv {t} {
  set d [debug read_block VRAM 0x8000 32768]
  set f [open D:/MSX/__work/_spacetaxi/msx2/build/vram_$t.bin wb]
  fconfigure $f -translation binary
  puts -nonewline $f $d
  close $f
}
foreach t $::env(DT) { after time $t [list dumpv $t] }
after time [expr {[lindex $::env(DT) end] + 1}] exit
