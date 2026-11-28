set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]
puts $f [openmsx_info romtype]
close $f; exit
