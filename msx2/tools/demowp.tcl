set ::log {}
after time 66.0 {
  debug set_watchpoint write_mem 0xDA20 {} { lappend ::log "[format %.3f [machine_info time]] pc=[format %04X [reg PC]] bank=[peek 0xC300] v=[peek 0xDA20]" ; if {[llength $::log] > 60} { debug remove_watchpoint [lindex [debug list_watchpoints] 0] } }
}
after time 67 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/demowp.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
