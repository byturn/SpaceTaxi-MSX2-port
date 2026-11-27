set ::n 0; set ::log {}
after time 29 {
  debug set_bp 0x7811 {} {lappend ::log $::n; set ::n 0}
  debug set_bp 0x80F1 {} {incr ::n}
}
after time 31 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; puts $f $::log; close $f; exit }
