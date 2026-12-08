// tb_equiv.v - self-checking testbench: ORIGINAL vs WATERMARKED vs OBFUSCATED controller.
//
// All three controllers get the same clk/reset/Opcode/Zero and run side by side.
//   (a) From every reachable original state (0-8), for both Zero values and all 64 opcodes,
//       hold the opcode for 4 clocks: original and WM must match every clock, except the one
//       documented difference (DECODE + T0 -> W1). That path must then return to FETCH.
//   (b) Partial trigger (T0 / T0,T1 / T0,T1,T2), hold, then every wrong opcode -> FETCH
//       in one clock (no hang); a normal lw then runs correctly.
//   (c) Full trigger -> 16-clock DUMP on ALUOp equals WM_SIG, then FETCH. Pairs are written
//       to results\sim_dump.txt for scripts\signature.py --decode-file.
//   Always on: WM and OBF must be identical every clock; in W1/W2/W3/DUMP no control signal
//   other than ALUOp may be 1 (no memory, register or PC writes).
`timescale 1ns/1ps

module tb_equiv;
	// Same encodings as the RTL //
	localparam FETCH = 4'h0, DECODE = 4'h1, MEMADRCOMP = 4'h2, MEMACCESSL = 4'h3, MEMREADEND = 4'h4,
	           MEMACCESSS = 4'h5, EXECUTION = 4'h6, RTYPEEND = 4'h7, BEQ = 4'h8;
	localparam W1 = 4'hA, W2 = 4'hD, W3 = 4'h9, DUMP = 4'hF;
	localparam [5:0] LW = 6'b100011, SW = 6'b101011, RTYPE = 6'b000000, BEQOP = 6'b000100;
	localparam [5:0] T0 = 6'b110110, T1 = 6'b011011, T2 = 6'b101101, T3 = 6'b110011;
	`include "wm_sig.vh"	// WM_SIG: the expected signature

	reg clk = 0, reset = 1, Zero = 0;
	reg [5:0] Opcode = 6'b0;
	always #5 clk = ~clk;	// 10 ns clock (simulation drives the controller clock directly)

	// Outputs of each DUT bundled into one 14-bit vector + state //
	wire [13:0] out_ref, out_wm, out_obf;
	wire [3:0]  st_ref, st_wm, st_obf;

	MIPS_CONTROLLER u_ref (.clk(clk), .reset(reset), .Opcode(Opcode), .Zero(Zero),
		.IorD(out_ref[13]), .MemRead(out_ref[12]), .MemWrite(out_ref[11]), .MemtoReg(out_ref[10]),
		.IRWrite(out_ref[9]), .PCSource(out_ref[8]), .ALUSrcB(out_ref[7:6]), .ALUSrcA(out_ref[5]),
		.RegWrite(out_ref[4]), .RegDst(out_ref[3]), .PCSel(out_ref[2]), .ALUOp(out_ref[1:0]),
		.state(st_ref));

	MIPS_CONTROLLER_WM u_wm (.clk(clk), .reset(reset), .Opcode(Opcode), .Zero(Zero),
		.IorD(out_wm[13]), .MemRead(out_wm[12]), .MemWrite(out_wm[11]), .MemtoReg(out_wm[10]),
		.IRWrite(out_wm[9]), .PCSource(out_wm[8]), .ALUSrcB(out_wm[7:6]), .ALUSrcA(out_wm[5]),
		.RegWrite(out_wm[4]), .RegDst(out_wm[3]), .PCSel(out_wm[2]), .ALUOp(out_wm[1:0]),
		.state(st_wm));

	MIPS_CONTROLLER_WM_OBF u_obf (.clk(clk), .reset(reset), .Opcode(Opcode), .Zero(Zero),
		.IorD(out_obf[13]), .MemRead(out_obf[12]), .MemWrite(out_obf[11]), .MemtoReg(out_obf[10]),
		.IRWrite(out_obf[9]), .PCSource(out_obf[8]), .ALUSrcB(out_obf[7:6]), .ALUSrcA(out_obf[5]),
		.RegWrite(out_obf[4]), .RegDst(out_obf[3]), .PCSel(out_obf[2]), .ALUOp(out_obf[1:0]),
		.state(st_obf));

`ifdef GATE
	// Gate-level mode (+define+GATE): the post-fit netlist of the ONE-HOT re-encoded build
	// (WM_CTRL_NOSTATE, no state port) runs next to the RTL WM controller and must produce
	// exactly the same outputs every clock, for every stimulus of tests (a), (b) and (c).
	wire [13:0] out_gate;
	WM_CTRL_NOSTATE u_gate (.clk(clk), .reset(reset), .Opcode(Opcode), .Zero(Zero),
		.IorD(out_gate[13]), .MemRead(out_gate[12]), .MemWrite(out_gate[11]), .MemtoReg(out_gate[10]),
		.IRWrite(out_gate[9]), .PCSource(out_gate[8]), .ALUSrcB(out_gate[7:6]), .ALUSrcA(out_gate[5]),
		.RegWrite(out_gate[4]), .RegDst(out_gate[3]), .PCSel(out_gate[2]), .ALUOp(out_gate[1:0]));
	integer gate_checks = 0;
	always @(posedge clk) begin
		#2;
		gate_checks = gate_checks + 1;
		if (out_gate !== out_wm) fail("one-hot gate netlist differs from RTL WM");
	end
`endif

	integer errors = 0, checks = 0, exceptions = 0, aborts = 0;

	task fail(input [8*64-1:0] msg);
		begin
			errors = errors + 1;
			if (errors <= 20)
				$display("ERROR @%0t: %0s | ref st=%h out=%b | wm st=%h out=%b | Opcode=%b",
				         $time, msg, st_ref, out_ref, st_wm, out_wm, Opcode);
		end
	endtask

	// Always-on checks, sampled 2 ns after each rising edge //
	function is_wm_state(input [3:0] s);
		is_wm_state = (s == W1) || (s == W2) || (s == W3) || (s == DUMP);
	endfunction

	always @(posedge clk) begin
		#2;
		if ({st_wm, out_wm} !== {st_obf, out_obf}) fail("WM and OBF differ");
		if (is_wm_state(st_wm) && (out_wm[13:2] !== 12'b0)) fail("control signal active in a WM state");
	end

	// Helpers //
	task step;	// one rising clock edge, then let outputs settle
		begin
			@(posedge clk); #1;
		end
	endtask

	task do_reset;
		begin
			@(negedge clk); reset = 1; Opcode = 6'b0; Zero = 0;
			@(negedge clk); reset = 0;
		end
	endtask

	task check_same(input [8*64-1:0] msg);
		begin
			checks = checks + 1;
			if ({st_ref, out_ref} !== {st_wm, out_wm}) fail(msg);
		end
	endtask

	task expect_wm_state(input [3:0] s, input [8*64-1:0] msg);
		begin
			checks = checks + 1;
			if (st_wm !== s) fail(msg);
		end
	endtask

	// Reset, then drive both FSMs into original state s using legal instructions //
	task goto_state(input [3:0] s);
		begin
			do_reset;
			case (s)
				FETCH:      ;
				DECODE:     begin Opcode = RTYPE; step; end
				MEMADRCOMP: begin Opcode = LW; repeat (2) step; end
				MEMACCESSL: begin Opcode = LW; repeat (3) step; end
				MEMREADEND: begin Opcode = LW; repeat (4) step; end
				MEMACCESSS: begin Opcode = SW; repeat (3) step; end
				EXECUTION:  begin Opcode = RTYPE; repeat (2) step; end
				RTYPEEND:   begin Opcode = RTYPE; repeat (3) step; end
				BEQ:        begin Opcode = BEQOP; repeat (2) step; end
			endcase
			if (st_ref !== s || st_wm !== s) fail("goto_state did not reach the state");
		end
	endtask

	// Apply the first k trigger codes starting from reset (ends in W1, W2 or W3) //
	task partial_trigger(input integer k);
		begin
			do_reset;
			Opcode = T0; step;		// FETCH -> DECODE
			step;				// DECODE -> W1
			if (k >= 2) begin Opcode = T1; step; end	// W1 -> W2
			if (k >= 3) begin Opcode = T2; step; end	// W2 -> W3
		end
	endtask

	// Run one lw on the WM controller and check the path 1-2-3-4-0 //
	task check_lw_path;
		begin
			Opcode = LW;
			step; expect_wm_state(DECODE,     "lw after abort: DECODE");
			step; expect_wm_state(MEMADRCOMP, "lw after abort: MEMADRCOMP");
			step; expect_wm_state(MEMACCESSL, "lw after abort: MEMACCESSL");
			step; expect_wm_state(MEMREADEND, "lw after abort: MEMREADEND");
			step; expect_wm_state(FETCH,      "lw after abort: FETCH");
		end
	endtask

	// Full trigger + read the 16-clock dump; returns the 32 collected bits //
	task full_trigger_dump(input integer fd, input random_ops, output [31:0] got);
		integer i;
		begin
			partial_trigger(3);
			Opcode = T3; step;		// W3 -> DUMP
			expect_wm_state(DUMP, "full trigger: DUMP reached");
			got = 32'b0;
			for (i = 0; i < 16; i = i + 1) begin
				expect_wm_state(DUMP, "still in DUMP");
				got = {got[29:0], out_wm[1:0]};	// ALUOp, MSB pair first
				if (fd != 0) $fdisplay(fd, "%b", out_wm[1:0]);
				if (random_ops) Opcode = $random;	// opcode must not matter during DUMP
				step;
			end
			expect_wm_state(FETCH, "DUMP returns to FETCH after 16 clocks");
		end
	endtask

	integer s, z, op, k, n, fd;
	reg [3:0] prev;
	reg diverged;
	reg [5:0] hold_code, next_code;
	reg [31:0] got;

	initial begin
		$display("=== tb_equiv: original vs watermarked (+ obfuscated) ===");
		$display("WM_SIG = %h", WM_SIG);

		// Trigger codes must not be legal instructions //
		if (T0 == LW || T0 == SW || T0 == RTYPE || T0 == BEQOP ||
		    T1 == LW || T1 == SW || T1 == RTYPE || T1 == BEQOP ||
		    T2 == LW || T2 == SW || T2 == RTYPE || T2 == BEQOP ||
		    T3 == LW || T3 == SW || T3 == RTYPE || T3 == BEQOP) fail("trigger code is a legal opcode");

		// ---------------- (a) equivalence from every reachable state ----------------
		for (s = 0; s <= 8; s = s + 1)
			for (z = 0; z <= 1; z = z + 1)
				for (op = 0; op < 64; op = op + 1) begin
					goto_state(s);
					Zero = z; Opcode = op; #1;
					check_same("(a) outputs differ in start state");
					diverged = 0;
					repeat (4) begin
						prev = st_ref;
						step;
						if (!diverged && prev == DECODE && op == T0) begin
							// the single documented difference
							exceptions = exceptions + 1;
							checks = checks + 1;
							if (st_ref !== FETCH || st_wm !== W1) fail("(a) T0 path: expected ref FETCH / wm W1");
							diverged = 1;
						end else if (!diverged)
							check_same("(a) outputs differ");
					end
					if (diverged) begin
						// T0 still held -> WM holds in W1; the next non-trigger opcode returns to FETCH
						expect_wm_state(W1, "(a) T0 held: should hold in W1");
						Opcode = RTYPE; step;
						expect_wm_state(FETCH, "(a) T0 path did not return to FETCH");
					end
				end
		$display("(a) done: %0d checks, %0d T0 exceptions, %0d errors", checks, exceptions, errors);

		// ---------------- (b) partial trigger, then every wrong opcode ----------------
		for (k = 1; k <= 3; k = k + 1) begin
			hold_code = (k == 1) ? T0 : (k == 2) ? T1 : T2;
			next_code = (k == 1) ? T1 : (k == 2) ? T2 : T3;
			for (op = 0; op < 64; op = op + 1)
				if (op != hold_code && op != next_code) begin
					partial_trigger(k);
					repeat (3) step;	// switches not changed yet: must hold in Wk
					expect_wm_state((k == 1) ? W1 : (k == 2) ? W2 : W3, "(b) did not hold in Wk");
					Opcode = op; step;	// wrong opcode
					expect_wm_state(FETCH, "(b) wrong opcode did not abort to FETCH");
					aborts = aborts + 1;
					check_lw_path;		// processor works normally afterwards
				end
		end
		$display("(b) done: %0d aborts tested, %0d errors so far", aborts, errors);

		// ---------------- (c) full trigger and signature dump ----------------
		fd = $fopen("../results/sim_dump.txt", "w");
		full_trigger_dump(fd, 0, got);
		$fclose(fd);
		$display("(c) dump = %h, expected WM_SIG = %h", got, WM_SIG);
		if (got !== WM_SIG) fail("(c) dumped signature does not match WM_SIG");
		full_trigger_dump(0, 1, got);	// again, with random opcodes during DUMP
		if (got !== WM_SIG) fail("(c) dump changed when opcode changed during DUMP");
		check_lw_path;

`ifdef GATE
		$display("GATE: one-hot netlist compared with RTL WM on %0d clocks", gate_checks);
`endif
		$display("TOTAL: %0d checks, %0d errors", checks, errors);
		if (errors == 0) $display("RESULT: PASS");
		else             $display("RESULT: FAIL");
		$finish;
	end
endmodule
