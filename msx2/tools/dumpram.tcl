# dump SCR COL CHR CH6 at time AT into build/ram_*.bin (debug read_block)
set at $::env(AT)
after time $at {
  foreach {name addr len} {scr 0xC400 1000 col 0xC800 1000 chr 0xD200 2048 ch6 0xE000 2048} {
    set f [open "D:/MSX/__work/_spacetaxi/msx2/build/ram_$name.bin" wb]
    fconfigure $f -translation binary
    puts -nonewline $f [debug read_block memory $addr $len]
    close $f
  }
  exit
}
