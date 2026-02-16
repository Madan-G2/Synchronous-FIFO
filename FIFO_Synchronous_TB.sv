`timescale 1ns/1ps

module syn_fifo_tb;
parameter DATA_WIDTH =8;

logic clk , rst;
logic w_en, r_en;
logic  [DATA_WIDTH-1:0] data_in;
logic [DATA_WIDTH-1:0] data_out;
logic full, empty;

logic [DATA_WIDTH-1:0] wdata_q[$], wdata;

syn_fifo f1(.clk(clk), .rst(rst),.w_en(w_en), .r_en(r_en), .data_in(data_in),.data_out(data_out),.full(full), .empty(empty));

always #5 clk = ~clk;

initial begin 
clk = 1'b0; 
rst = 1'b0;
w_en = 1'b0;
data_in=0;

repeat(10)@(posedge clk); 
rst = 1'b1;
 
 repeat (2)begin 
 for(int i=0;i<30;i++)begin 
 @(posedge clk)
 w_en = (i%2 == 0)?1'b1:1'b0;
 if(w_en & !full)begin 
 data_in = $urandom;
 wdata_q.push_back(data_in);
 
 end 
 
 end
 #50;
 end
 end

initial begin 
clk =1'b0;
rst = 1'b0;
r_en = 1'b0;

repeat(20)@(posedge clk);
rst = 1'b1;

repeat (2) begin

for(int i=0;i<30;i++)begin 
@(posedge clk);
r_en = (i%2 == 0)?1'b1:1'b0;
if(r_en & !empty)begin 
#1;
wdata=wdata_q.pop_front();
if(data_out != wdata)
$error("time = %0t: comparison Failed: expected wr_data=%0h,r_data=%h",$time,wdata,data_out);
else 
$display("time = %0t: comparison Passed: expected wr_data=%0h,r_data=%h",$time,wdata,data_out);
end
end
#50;
end
end
initial begin 
$dumpfile("dump.vcd");
$dumpvars;
end

endmodule
