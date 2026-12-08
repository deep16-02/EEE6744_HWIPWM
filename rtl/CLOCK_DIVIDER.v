module CLOCK_DIVIDER(clk, clkout);
	input clk;
	output reg clkout;
	reg [25:0] cnt;
	
	always @(posedge clk) begin
		cnt = cnt + 1;
		if (cnt == 26'b11111111111111111111111111) begin 
			clkout = ~clkout; 
			cnt = 26'b0; 
		end
	end
		
endmodule