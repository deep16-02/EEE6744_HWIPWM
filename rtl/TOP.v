// TOP.v - HaHa 3X board top level (MAX 10 10M50SAE144C8G).
// Same signals as ref\TOP.v; pin numbers are the HaHa 3X ones (board\HAHA3X_PINS.md),
// and the switches are active-high on the 3X, so they are no longer inverted.
//
// Parameter WM selects the controller:
//   WM = 0 : original MIPS_CONTROLLER
//   WM = 1 : watermarked MIPS_CONTROLLER_WM
//   WM = 2 : watermarked, obfuscated signature MIPS_CONTROLLER_WM_OBF
// The Quartus build sets WM per project (set_parameter -name WM <n>).
//
// OPCODE LOAD BUTTON (demo wrapper only, the controllers are unchanged):
// the opcode switches S2..S7 do not drive the controller directly. A 6-bit opcode register
// (it plays the role of the instruction register) takes their value only when BTN1 is pressed,
// so the switches can be changed at leisure without the slow controller clock catching a
// half-set opcode. Reset (S0) and Zero (S1) still come straight from the switches.
// S0 (reset) does NOT clear the opcode register: it keeps the last loaded value.
// At power-up / after programming the register is 000000 (R-type).
module TOP #(
	parameter WM = 1,
	parameter DEBOUNCE_CYCLES = 1000000	// 20 ms at 50 MHz (the testbench uses a smaller value)
) (CLK_50, SW, BTN1, LED, SEG);
	// FPGA clock //
	input CLK_50;			// PIN_26

	// FPGA User Interface //
	output [1:0] LED;		// LED0, LED1 (active high) //
	output reg [7:0] SEG;	// 7 segment display: light up = '1', no light = '0' //
							// SEG[6:0] lights up G,F,...,A sections, respectively //
							// SEG[7] lights up display point (DP) //

	// FPGA Button/Switch //
	input [7:0] SW;			// Slide switches S0..S7: switch ON = '1', OFF = '0' //
	input BTN1;				// Push button BTN1, PIN_84: reads '1' while pressed = load opcode //

	wire clk_in;			// 50 MHz board clock into the clock divider
	wire clk_out;			// slow clock (about 0.37 Hz) for the controller
	wire rst;
	wire [5:0] Opcode;
	wire Zero;
	wire IorD, MemWrite, MemRead, MemtoReg, IRWrite, PCSource, RegDst, RegWrite, ALUSrcA, PCSel;
	wire [1:0] ALUSrcB;
	wire [1:0] ALUOp;
	wire [3:0] state;

	assign clk_in = CLK_50;		// PIN_26

	// Controller inputs: HaHa 3X switches are active-high, so no inversion //
	assign rst       = SW[0];	// S0: PIN_97 (ON = reset)
	assign Zero      = SW[1];	// S1: PIN_96
	// Opcode switches (they reach the controller only through the load register below):
	// SW[2] = S2 PIN_93 = Opcode[0], SW[3] = S3 PIN_92, SW[4] = S4 PIN_91,
	// SW[5] = S5 PIN_90, SW[6] = S6 PIN_89, SW[7] = S7 PIN_87 = Opcode[5] (MSB)

	// ---------------- Opcode load button (everything below runs on CLK_50) ----------------

	// 1) BTN1 into the CLK_50 domain: 2 flip-flops against metastability //
	reg btn_meta = 1'b0, btn_sync = 1'b0;
	always @(posedge CLK_50) begin
		btn_meta <= BTN1;
		btn_sync <= btn_meta;
	end

	// 2) Debounce: take the new button level only after it stayed the same for 20 ms //
	reg [19:0] db_cnt = 20'd0;
	reg btn_stable = 1'b0;
	always @(posedge CLK_50) begin
		if (btn_sync == btn_stable)
			db_cnt <= 20'd0;				// no change (or a bounce went back): restart
		else if (db_cnt == DEBOUNCE_CYCLES - 1) begin
			btn_stable <= btn_sync;			// stable long enough: accept the new level
			db_cnt <= 20'd0;
		end else
			db_cnt <= db_cnt + 20'd1;
	end

	// 3) One pulse per press: the debounced level just went from 0 to 1 //
	reg btn_prev = 1'b0;
	always @(posedge CLK_50) btn_prev <= btn_stable;
	wire load_pulse = btn_stable & ~btn_prev;

	// 4) Opcode switches into the CLK_50 domain (2 flip-flops), loaded on the pulse //
	reg [5:0] sw_meta = 6'd0, sw_sync = 6'd0;
	reg [5:0] op_load = 6'd0;	// value of the last press (not cleared by S0)
	always @(posedge CLK_50) begin
		sw_meta <= SW[7:2];
		sw_sync <= sw_meta;
		if (load_pulse)
			op_load <= sw_sync;
	end

	// 5) Hand-over to the controller clock domain //
	// clk_out is itself a register clocked by CLK_50 (inside CLOCK_DIVIDER), so in the CLK_50
	// domain we know exactly where the controller clock edges are. clk_out_d is clk_out delayed
	// by one CLK_50 cycle. op_ctrl copies op_load only while clk_out_d = 1, i.e. at least one
	// CLK_50 cycle (20 ns) AFTER a controller rising edge and about 1.34 s BEFORE the next one.
	// All 6 bits change on the same CLK_50 edge, so at every controller edge the Opcode it sees
	// has been stable for over a second: it can never be changing or half-updated.
	reg clk_out_d = 1'b0;
	reg [5:0] op_ctrl = 6'd0;
	always @(posedge CLK_50) begin
		clk_out_d <= clk_out;
		if (clk_out_d)
			op_ctrl <= op_load;
	end

	assign Opcode = op_ctrl;	// the controller sees only the loaded opcode

	// Controller output on the LEDs: ALUOp (also carries the watermark dump) //
	assign LED[0] = ALUOp[0];	// LED0: PIN_110
	assign LED[1] = ALUOp[1];	// LED1: PIN_106

	// 7-segment display: current state in hex //
	always @(state) begin
		case (state)
			4'h0: SEG = 8'b00111111;
			4'h1: SEG = 8'b00000110;
			4'h2: SEG = 8'b01011011;
			4'h3: SEG = 8'b01001111;
			4'h4: SEG = 8'b01100110;
			4'h5: SEG = 8'b01101101;
			4'h6: SEG = 8'b01111101;
			4'h7: SEG = 8'b00000111;
			4'h8: SEG = 8'b01111111;
			4'h9: SEG = 8'b01101111;
			4'hA: SEG = 8'b01110111;
			4'hB: SEG = 8'b01111100;
			4'hC: SEG = 8'b00111001;
			4'hD: SEG = 8'b01011110;
			4'hE: SEG = 8'b01111001;
			4'hF: SEG = 8'b01110001;
		endcase
	end

	// Clock divider (unchanged from the lab) //
	CLOCK_DIVIDER myCLOCK_DIVIDER(.clk(clk_in), .clkout(clk_out));

	// Controller: pick the version with the WM parameter //
	generate
		if (WM == 0) begin : g_ctrl
			MIPS_CONTROLLER myMIPS_CONTROLLER(
				.clk(clk_out), .reset(rst), .Opcode(Opcode), .Zero(Zero),
				.IorD(IorD), .MemRead(MemRead), .MemWrite(MemWrite), .MemtoReg(MemtoReg),
				.IRWrite(IRWrite), .PCSource(PCSource), .ALUSrcB(ALUSrcB), .ALUSrcA(ALUSrcA),
				.RegWrite(RegWrite), .RegDst(RegDst), .PCSel(PCSel), .ALUOp(ALUOp), .state(state));
		end else if (WM == 1) begin : g_ctrl
			MIPS_CONTROLLER_WM myMIPS_CONTROLLER(
				.clk(clk_out), .reset(rst), .Opcode(Opcode), .Zero(Zero),
				.IorD(IorD), .MemRead(MemRead), .MemWrite(MemWrite), .MemtoReg(MemtoReg),
				.IRWrite(IRWrite), .PCSource(PCSource), .ALUSrcB(ALUSrcB), .ALUSrcA(ALUSrcA),
				.RegWrite(RegWrite), .RegDst(RegDst), .PCSel(PCSel), .ALUOp(ALUOp), .state(state));
		end else begin : g_ctrl
			MIPS_CONTROLLER_WM_OBF myMIPS_CONTROLLER(
				.clk(clk_out), .reset(rst), .Opcode(Opcode), .Zero(Zero),
				.IorD(IorD), .MemRead(MemRead), .MemWrite(MemWrite), .MemtoReg(MemtoReg),
				.IRWrite(IRWrite), .PCSource(PCSource), .ALUSrcB(ALUSrcB), .ALUSrcA(ALUSrcA),
				.RegWrite(RegWrite), .RegDst(RegDst), .PCSel(PCSel), .ALUOp(ALUOp), .state(state));
		end
	endgenerate

endmodule
