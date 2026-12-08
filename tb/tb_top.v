// tb_top.v - self-checking testbench for the board top level TOP.v (opcode load button).
//
// Two TOPs get the same CLK_50 / switches / BTN1: dut = watermarked (WM=1), orig = original (WM=0).
// The slow clock comes from tb\CLOCK_DIVIDER_SIM.v (10.2 us period instead of 2.7 s) and the
// debounce time is 16 CLK_50 cycles instead of 20 ms; everything else is the real TOP.v.
// Checks:
//   1) reset: state 0 while S0 is ON
//   2) switches changing WITHOUT a press do not change the controller's Opcode
//   3) one (bouncy) press loads the opcode exactly once; lw then runs 0-1-2-3-4
//   4) S0 (reset) keeps the loaded opcode
//   5) full trigger T0..T3 with presses (switches flipped slowly across clock edges in between)
//      -> A, D, 9, F; the 16 LED pairs during F equal WM_SIG; then FETCH
//   6) abort: at D load lw -> FETCH, then the lw path 0-1-2-3-4
//   Always on: Opcode only changes while the slow clock is high and never within 20 ns of a
//   controller rising edge; one load pulse per press; the original never enters a state > 8.
`timescale 1ns/1ps

module tb_top;
	localparam [5:0] LW = 6'b100011, RTYPE = 6'b000000;
	localparam [5:0] T0 = 6'b110110, T1 = 6'b011011, T2 = 6'b101101, T3 = 6'b110011;
	`include "wm_sig.vh"	// WM_SIG: the expected signature

	reg CLK_50 = 1'b0;
	always #10 CLK_50 = ~CLK_50;	// 50 MHz

	reg [7:0] SW = 8'b0000_0001;	// S0 ON (reset), all opcode switches OFF
	reg BTN1 = 1'b0;
	wire [1:0] LED, LED_o;
	wire [7:0] SEG, SEG_o;

	TOP #(.WM(1), .DEBOUNCE_CYCLES(16)) dut  (.CLK_50(CLK_50), .SW(SW), .BTN1(BTN1), .LED(LED),   .SEG(SEG));
	TOP #(.WM(0), .DEBOUNCE_CYCLES(16)) orig (.CLK_50(CLK_50), .SW(SW), .BTN1(BTN1), .LED(LED_o), .SEG(SEG_o));

	integer errors = 0, presses = 0, loads = 0, i, fd;
	reg [31:0] got;

	task fail(input [8*64-1:0] msg);
		begin
			errors = errors + 1;
			$display("ERROR at %0t: %0s (state=%h Opcode=%b)", $realtime, msg, dut.state, dut.Opcode);
		end
	endtask

	// ---------- always-on monitors ----------
	// Count load pulses (must equal the number of presses)
	always @(posedge CLK_50) if (dut.load_pulse) loads = loads + 1;

	// Opcode must never change near a controller rising edge
	realtime t_rise = -1.0e9, t_opchg = -1.0e9;
	always @(posedge dut.clk_out) begin
		if ($realtime - t_opchg < 20.0) fail("Opcode changed < 20 ns before a controller edge");
		t_rise = $realtime;
	end
	always @(dut.Opcode) if ($realtime > 0) begin
		if (dut.clk_out !== 1'b1)         fail("Opcode changed while the slow clock was low");
		if ($realtime - t_rise < 20.0)    fail("Opcode changed < 20 ns after a controller edge");
		t_opchg = $realtime;
	end

	// The original controller has no hidden states
	always @(orig.state) if (orig.state > 4'h8) fail("original entered a state above 8");

	// ---------- helpers ----------
	task clk;	// one controller clock: wait for its rising edge, let the state settle
		begin @(posedge dut.clk_out); #1; end
	endtask

	// Flip the 6 opcode switches one at a time, 6 us apart (about 3 slow clocks in total),
	// so that controller edges happen while the switches are half set, like by hand.
	task set_sw(input [5:0] op);
		integer b;
		begin
			for (b = 5; b >= 0; b = b - 1) begin
				#6000 SW[2 + b] = op[b];
			end
		end
	endtask

	// One press of BTN1 with contact bounce on press and release
	task press;
		begin
			presses = presses + 1;
			BTN1 = 1; #40 BTN1 = 0; #40 BTN1 = 1; #40 BTN1 = 0; #40 BTN1 = 1;	// bounce
			#3000;																	// held
			BTN1 = 0; #40 BTN1 = 1; #40 BTN1 = 0;									// bounce on release
			#2000;
		end
	endtask

	// Wait up to n controller clocks for state s
	task wait_state(input [3:0] s, input integer n, input [8*64-1:0] msg);
		integer k;
		begin
			k = 0;
			while (dut.state !== s && k < n) begin clk; k = k + 1; end
			if (dut.state !== s) fail(msg);
		end
	endtask

	// Check the next states are exactly the given lw path 1-2-3-4-0 (called in FETCH)
	task check_lw_path;
		begin
			clk; if (dut.state !== 4'h1) fail("lw: expected 1");
			clk; if (dut.state !== 4'h2) fail("lw: expected 2");
			clk; if (dut.state !== 4'h3) fail("lw: expected 3");
			clk; if (dut.state !== 4'h4) fail("lw: expected 4");
			clk; if (dut.state !== 4'h0) fail("lw: expected 0");
		end
	endtask

	// ---------- test sequence ----------
	initial begin
		$timeformat(-9, 0, " ns", 0);				// print %t in ns
		$display("=== tb_top: TOP.v with the opcode load button (WM=1 vs WM=0) ===");

		// 1) reset
		repeat (3) clk;
		if (dut.state !== 4'h0) fail("state not 0 during reset");
		SW[0] = 0;									// S0 OFF: run
		wait_state(4'h6, 8, "R-type (power-up opcode 000000) did not reach 6");
		$display("(1) reset and power-up opcode 000000 (R-type): ok");

		// 2) switches to lw without a press: Opcode and the R-type loop must not change
		set_sw(LW);
		repeat (6) begin
			clk;
			if (dut.Opcode !== RTYPE) fail("Opcode changed without a press");
			if (!(dut.state == 4'h0 || dut.state == 4'h1 || dut.state == 4'h6 || dut.state == 4'h7))
				fail("state left the R-type loop without a press");
		end
		if (loads != 0) fail("load pulse without a press");
		$display("(2) switches changed without a press: Opcode stayed 000000, loads = %0d", loads);

		// 3) one bouncy press loads lw exactly once
		press;
		if (loads != 1)         fail("one press did not give exactly one load");
		if (dut.op_load !== LW) fail("press did not load the switches");
		wait_state(4'h0, 8, "no FETCH after loading lw");
		check_lw_path;
		$display("(3) one press -> %0d load, Opcode = %b, lw path 0-1-2-3-4-0 ok", loads, dut.Opcode);

		// 4) reset keeps the loaded opcode
		SW[0] = 1; repeat (3) clk;
		if (dut.Opcode !== LW) fail("reset changed the opcode register");
		SW[0] = 0;
		$display("(4) S0 reset kept Opcode = %b", dut.Opcode);

		// 5) full trigger with presses
		set_sw(T0); press;
		wait_state(4'hA, 12, "T0 did not reach A");
		set_sw(T1);									// takes ~3 slow clocks: must hold in A
		if (dut.state !== 4'hA) fail("left A while the switches were moving");
		press;
		wait_state(4'hD, 4, "T1 did not reach D");
		set_sw(T2);
		if (dut.state !== 4'hD) fail("left D while the switches were moving");
		press;
		wait_state(4'h9, 4, "T2 did not reach 9");
		set_sw(T3);
		if (dut.state !== 4'h9) fail("left 9 while the switches were moving");
		press;
		wait_state(4'hF, 4, "T3 did not reach F");
		// in F now: pair 0 is on the LEDs; read 16 pairs, one per controller clock
		fd = $fopen("../results/top_sim_dump.txt", "w");
		got = 32'd0;
		for (i = 0; i < 16; i = i + 1) begin
			if (dut.state !== 4'hF) fail("left DUMP early");
			got = {got[29:0], LED[1], LED[0]};
			$fdisplay(fd, "%b%b", LED[1], LED[0]);
			clk;
		end
		$fclose(fd);
		if (dut.state !== 4'h0) fail("no FETCH after 16 dump clocks");
		if (got !== WM_SIG)     fail("LED dump is not the signature");
		$display("(5) trigger with presses: A, D, 9, F reached; LED dump = %h, expected %h", got, WM_SIG);

		// 6) abort at D with lw
		set_sw(T0); press;
		wait_state(4'hA, 12, "abort test: T0 did not reach A");
		set_sw(T1); press;
		wait_state(4'hD, 4, "abort test: T1 did not reach D");
		set_sw(LW); press;
		wait_state(4'h0, 4, "abort: lw at D did not go to FETCH");
		check_lw_path;
		$display("(6) abort at D with lw -> 0, then lw path 0-1-2-3-4-0 ok");

		if (loads != presses) fail("number of loads differs from number of presses");
		$display("presses = %0d, load pulses = %0d", presses, loads);
		$display("TOTAL errors: %0d", errors);
		if (errors == 0) $display("RESULT: PASS"); else $display("RESULT: FAIL");
		$finish;
	end
endmodule
