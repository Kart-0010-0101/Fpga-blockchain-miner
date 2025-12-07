// SHA-256 message schedule (iterative, 1 word per cycle)
module sha256_schedule (
  input  logic        clk,
  input  logic        rst,
  input  logic        load,          // pulse to load 16 words from block
  input  logic [511:0] block,        // big-endian padded 512-bit block
  input  logic [5:0]  t,             // round index 0..63
  output logic [31:0] Wt             // word for the current round
);
  // circular buffer of 16 words
  logic [31:0] Wmem [0:15];

  // big-endian extract: W0 is the MSB word
  function automatic [31:0] be32(input [511:0] b, input int idx);
    be32 = b[511 - 32*idx -: 32];
  endfunction

  // ?0, ?1 (small sigmas)
  function automatic [31:0] sr0(input [31:0] x);
    sr0 = {x[6:0],x[31:7]} ^ {x[17:0],x[31:18]} ^ (x >> 3);
  endfunction
  function automatic [31:0] sr1(input [31:0] x);
    sr1 = {x[16:0],x[31:17]} ^ {x[18:0],x[31:19]} ^ (x >> 10);
  endfunction

  // load 16 words on demand
  integer i;
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      for (i=0;i<16;i++) Wmem[i] <= 32'd0;
    end else if (load) begin
      for (i=0;i<16;i++) Wmem[i] <= be32(block, i);
    end else if (t >= 6'd16) begin
      // expand next word when t>=16, write into circular slot
      Wmem[t[3:0]] <= sr1(Wmem[(t-2) & 6'h0F])
                    + Wmem[(t-7)  & 6'h0F]
                    + sr0(Wmem[(t-15) & 6'h0F])
                    + Wmem[(t-16) & 6'h0F]; // == Wmem[t&15]
    end
  end

  // combinational read for current round
  always_comb begin
    if (t < 6'd16)  Wt = Wmem[t[3:0]];
    else            Wt = sr1(Wmem[(t-2) & 6'h0F])
                       + Wmem[(t-7)  & 6'h0F]
                       + sr0(Wmem[(t-15) & 6'h0F])
                       + Wmem[(t-16) & 6'h0F];
  end
endmodule

