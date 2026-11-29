proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 5 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
proc psg {r} { return [debug read "PSG regs" $r] }
proc snap {t} {
  set s 0xC140
  set f [open D:/MSX/__work/_spacetaxi/msx2/build/siren.txt a]
  puts $f "t=$t f1=[peek [expr {$s+7}]],[peek [expr {$s+8}]] ctrl1=[peek [expr {$s+11}]] ad=[peek [expr {$s+12}]] sr=[peek [expr {$s+13}]] psg tone2=[psg 2],[psg 3] vol=[psg 8],[psg 9],[psg 10] mix=[psg 7]"
  close $f
}
for {set t 31} {$t < 50} {set t [expr {$t+0.5}]} { after time $t [list snap $t] }
after time 50 exit
