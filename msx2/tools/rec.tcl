# record the audio of the menu -> first level transition to build/a.wav
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {12 15 18 21 24 27 30 33} { after time $t [list press 8 1 0.4] }
after time 24 { record start -audioonly D:/MSX/__work/_spacetaxi/msx2/build/a.wav }
after time 40 { record stop; after time 1 exit }
