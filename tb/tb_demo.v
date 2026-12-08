// tb_demo.v - short directed run of the WATERMARKED controller, for wave screenshots.
// Order: reset, R-type, lw, sw, beq, a wrong-opcode abort, then the full trigger and the
// 16-clock signature dump. Each opcode is held for 2 clocks in the trigger, like slow
// hand-flipped switches. Use scripts\waves.do to open it in the ModelSim GUI.
`timescale 1ns/1ps

module tb_demo;
	localparam [5:0] LW = 6'b100011, SW = 6'b101011, RTYPE = 6'b000000, BEQOP = 6'b000100;
	localparam [5:0] T0 = 6'b110110, T1 = 6'b011011, T2 = 6'b101101, T3 = 6'b110011;

	reg clk = 0, reset = 1, Zero = 0;
	reg [5:0] Opcode = RTYPE;
	always #5 clk = ~clk;

	wire IorD, MemRead, MemWrite, MemtoReg, IRWrite, PCSource, ALUSrcA, RegWrite, RegDst, PCSel;
	wire [1:0] ALUSrcB, ALUOp;
	wire [3:0] state;

	MIPS_CONTROLLER_WM dut (.clk(clk), .reset(reset), .Opcode(Opcode), .Zero(Zero),
		.IorD(IorD), .MemRead(MemRead), .MemWrite(MemWrite), .MemtoReg(MemtoReg),
		.IRWrite(IRWrite), .PCSource(PCSource), .ALUSrcB(ALUSrcB), .ALUSrcA(ALUSrcA),
		.RegWrite(RegWrite), .RegDst(RegDst), .PCSel(PCSel), .ALUOp(ALUOp), .state(state));

	// Run one instruction: hold its opcode for n clocks, starting in FETCH //
	task run(input [5:0] op, input integer n);
		begin
			@(negedge clk) Opcode = op;
			repeat (n) @(posedge clk);
		end
	endtask

	initial begin
		#12 reset = 0;
		run(RTYPE, 4);	// 0-1-6-7-0
		run(LW,    5);	// 0-1-2-3-4-0
		run(SW,    4);	// 0-1-2-5-0
		run(BEQOP, 3);	// 0-1-8-0
		// abort: T0 enters W1, then a wrong opcode (lw) sends it back to FETCH
		run(T0,    3);	// 0-1-A-A
		run(LW,    1);	// A-0
		// full trigger, each code held 2 clocks
		run(T0,    3);	// 0-1-A-A
		run(T1,    2);	// D-D
		run(T2,    2);	// 9-9
		run(T3,    1);	// F (DUMP starts)
		run(RTYPE, 18);	// 16 dump clocks (opcode ignored), then FETCH
		#20 $stop;
	end
endmodule
