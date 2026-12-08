// WM_CTRL_NOSTATE.v - synthesis-test wrapper (controller-only builds, NOT used on the board).
//
// When the state register is a port of the controller module, Quartus does not extract it as a
// state machine (even if the port is left unconnected one level up), so the
// "State Machine Processing" setting (e.g. One-Hot) has no effect. The test builds therefore
// define the macro WM_NO_STATE_PORT, which removes the "state" port from MIPS_CONTROLLER_WM
// (see the `ifdef there). Quartus then extracts the FSM and re-encodes it. That lets us
//   1) compile with One-Hot and check by gate-level simulation that the watermark still works,
//   2) see the FSM (including W1/W2/W3/DUMP) in the State Machine Viewer.
// This wrapper only gives the gate-level netlist its own module name, so the testbench can run
// it next to the RTL MIPS_CONTROLLER_WM.
module WM_CTRL_NOSTATE (
	input clk,
	input reset,
	input [5:0] Opcode,
	input Zero,
	output IorD,
	output MemRead,
	output MemWrite,
	output MemtoReg,
	output IRWrite,
	output PCSource,
	output [1:0] ALUSrcB,
	output ALUSrcA,
	output RegWrite,
	output RegDst,
	output PCSel,
	output [1:0] ALUOp
);
	MIPS_CONTROLLER_WM u_ctrl (
		.clk(clk), .reset(reset), .Opcode(Opcode), .Zero(Zero),
		.IorD(IorD), .MemRead(MemRead), .MemWrite(MemWrite), .MemtoReg(MemtoReg),
		.IRWrite(IRWrite), .PCSource(PCSource), .ALUSrcB(ALUSrcB), .ALUSrcA(ALUSrcA),
		.RegWrite(RegWrite), .RegDst(RegDst), .PCSel(PCSel), .ALUOp(ALUOp)
	);
endmodule
