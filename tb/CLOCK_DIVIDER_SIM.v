// CLOCK_DIVIDER_SIM.v - SIMULATION-ONLY stand-in for rtl\CLOCK_DIVIDER.v (used by tb_top only).
// Same module name, ports and structure as the real divider (a CLK_50 register that toggles
// when a counter reaches its maximum), but with an 8-bit counter instead of 26 bits, so one slow
// clock period is 2 x 255 CLK_50 cycles (10.2 us) instead of 2.7 s. The real divider is never
// changed and is the one used in every Quartus build. Registers start at 0 like on the FPGA.
module CLOCK_DIVIDER(clk, clkout);
	input clk;
	output reg clkout = 1'b0;
	reg [7:0] cnt = 8'd0;

	always @(posedge clk) begin
		cnt = cnt + 1;
		if (cnt == 8'b11111111) begin
			clkout = ~clkout;
			cnt = 8'b0;
		end
	end
endmodule
