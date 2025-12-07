`timescale 1ns/1ps
module tb;
  logic clk=0; always #5 clk=~clk; // 100 MHz

  logic rst, start;
  logic [511:0] block;
  logic ready;
  logic [255:0] digest;

  sha256_core U(.clk(clk),.rst(rst),.start(start),.block(block),.ready(ready),.digest(digest));

  // "abc" padded block (big-endian), expressed as 16x32-bit words
  localparam [511:0] ABC = {
    32'h61626380, 32'h00000000, 32'h00000000, 32'h00000000,
    32'h00000000, 32'h00000000, 32'h00000000, 32'h00000000,
    32'h00000000, 32'h00000000, 32'h00000000, 32'h00000000,
    32'h00000000, 32'h00000000, 32'h00000000, 32'h00000018
  };

  localparam [255:0] EXP =
    256'hBA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD;

  initial begin
    rst=1; start=0; block=ABC;
    repeat (8)  @(posedge clk);
    rst=0;
    repeat (10) @(posedge clk);
    start=1; @(posedge clk); start=0;

    wait (ready);
    $display("Digest = %h", digest);
    if (digest === EXP) $display("PASS"); else $display("FAIL");
    #10 $finish;
  end
endmodule

