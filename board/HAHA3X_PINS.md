# HaHa 3X board pinout (MAX 10, 10M50SAE144C8G)

Source: course pin file from the HaHa 3X labs (exp9_des_pins.qsf, identical to Exp7
exp6_pins.qsf), copied here as haha3x_course_pins.qsf. All pins are 3.3-V LVTTL.

## Full board table
| Signal | Pin | Note |
|---|---|---|
| clk50 | PIN_26 | 50 MHz clock |
| sw[0]..sw[9] (slide switches S0..S9) | 97, 96, 93, 92, 91, 90, 89, 87, 86, 85 | |
| led[0]..led[7] | 110, 106, 105, 102, 101, 100, 99, 98 | active high |
| btn[0]..btn[2] | 88, 84, 83 | read HIGH when pressed |
| seg[0]..seg[7] | 123, 119, 117, 116, 118, 120, 126, 111 | active high; seg[6:0] = {G,F,E,D,C,B,A}, seg[7] = DP |

Polarity source: the course lab top.v says "LEDs and segments are active high; buttons read
HIGH when pressed", and the labs use `sw` directly with no inversion (switch in the "1"
position reads 1). Confirm with the reset test on the board.

## Values for this project (scripts/build.tcl)
```
set PART  "10M50SAE144C8G"

set PINS {
    CLK_50 PIN_26
    SW[0]  PIN_97
    SW[1]  PIN_96
    SW[2]  PIN_93
    SW[3]  PIN_92
    SW[4]  PIN_91
    SW[5]  PIN_90
    SW[6]  PIN_89
    SW[7]  PIN_87
    LED[0] PIN_110
    LED[1] PIN_106
    BTN1   PIN_84
}
set USE_PINS 1

set SEG_PINS {
    SEG[0] PIN_123
    SEG[1] PIN_119
    SEG[2] PIN_117
    SEG[3] PIN_116
    SEG[4] PIN_118
    SEG[5] PIN_120
    SEG[6] PIN_126
    SEG[7] PIN_111
}
```

## Required RTL change (rtl/TOP.v)
TOP.v was written for the old GOWIN HaHa V3.0, where switches are active-low, so it does
`rst = ~SW[0]`, `Zero = ~SW[1]`, `Opcode[i] = ~SW[i+2]`. On the HaHa 3X the switches are
active-high: remove the `~` on all eight switch inputs (otherwise reset is stuck ON when
SW0 is off). Update the pin comments in TOP.v to the numbers above. SEG encoding in TOP.v
(light = 1, SEG[6:0] = G..A, SEG[7] = DP) already matches the 3X board; no change needed.

Physical mapping used by the design:
- S0 = reset (on = reset), S1 = Zero, S2..S7 = Opcode[0]..Opcode[5] (S7 = MSB)
- BTN1 (btn[1], PIN_84) = load opcode: copies S2..S7 into the opcode register (added 3 Dec)
- LED0, LED1 = ALUOp[0], ALUOp[1] (watermark bits appear here during DUMP)
- 7-segment = current FSM state (hex)
