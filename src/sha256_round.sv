// One SHA-256 round (combinational) ? ModelSim 10.5b safe
module sha256_round (
  input  logic        clk,     // unused
  input  logic        rst,     // unused
  input  logic  [5:0] t,       // 0..63
  input  logic [31:0] Wt,      // word for this round
  input  logic [31:0] a,b,c,d,e,f,g,h,
  output logic [31:0] a2,b2,c2,d2,e2,f2,g2,h2
);
  // helpers (use shifts; avoid variable part-selects)
  function automatic [31:0] rotr(input [31:0] x, input int s);
    rotr = (x >> s) | (x << (32 - s));
  endfunction
  function automatic [31:0] BS0(input [31:0] x);
    BS0 = rotr(x,2) ^ rotr(x,13) ^ rotr(x,22);
  endfunction
  function automatic [31:0] BS1(input [31:0] x);
    BS1 = rotr(x,6) ^ rotr(x,11) ^ rotr(x,25);
  endfunction
  function automatic [31:0] Ch (input [31:0] x,y,z);
    Ch  = (x & y) ^ (~x & z);
  endfunction
  function automatic [31:0] Maj(input [31:0] x,y,z);
    Maj = (x & y) ^ (x & z) ^ (y & z);
  endfunction

  // K(t) as a plain case table (no arrays in functions)
  function automatic [31:0] Kc(input int i);
    case (i)
      0: Kc = 32'h428a2f98;  1: Kc = 32'h71374491;  2: Kc = 32'hb5c0fbcf;  3: Kc = 32'he9b5dba5;
      4: Kc = 32'h3956c25b;  5: Kc = 32'h59f111f1;  6: Kc = 32'h923f82a4;  7: Kc = 32'hab1c5ed5;
      8: Kc = 32'hd807aa98;  9: Kc = 32'h12835b01; 10: Kc = 32'h243185be; 11: Kc = 32'h550c7dc3;
     12: Kc = 32'h72be5d74; 13: Kc = 32'h80deb1fe; 14: Kc = 32'h9bdc06a7; 15: Kc = 32'hc19bf174;
     16: Kc = 32'he49b69c1; 17: Kc = 32'hefbe4786; 18: Kc = 32'h0fc19dc6; 19: Kc = 32'h240ca1cc;
     20: Kc = 32'h2de92c6f; 21: Kc = 32'h4a7484aa; 22: Kc = 32'h5cb0a9dc; 23: Kc = 32'h76f988da;
     24: Kc = 32'h983e5152; 25: Kc = 32'ha831c66d; 26: Kc = 32'hb00327c8; 27: Kc = 32'hbf597fc7;
     28: Kc = 32'hc6e00bf3; 29: Kc = 32'hd5a79147; 30: Kc = 32'h06ca6351; 31: Kc = 32'h14292967;
     32: Kc = 32'h27b70a85; 33: Kc = 32'h2e1b2138; 34: Kc = 32'h4d2c6dfc; 35: Kc = 32'h53380d13;
     36: Kc = 32'h650a7354; 37: Kc = 32'h766a0abb; 38: Kc = 32'h81c2c92e; 39: Kc = 32'h92722c85;
     40: Kc = 32'ha2bfe8a1; 41: Kc = 32'ha81a664b; 42: Kc = 32'hc24b8b70; 43: Kc = 32'hc76c51a3;
     44: Kc = 32'hd192e819; 45: Kc = 32'hd6990624; 46: Kc = 32'hf40e3585; 47: Kc = 32'h106aa070;
     48: Kc = 32'h19a4c116; 49: Kc = 32'h1e376c08; 50: Kc = 32'h2748774c; 51: Kc = 32'h34b0bcb5;
     52: Kc = 32'h391c0cb3; 53: Kc = 32'h4ed8aa4a; 54: Kc = 32'h5b9cca4f; 55: Kc = 32'h682e6ff3;
     56: Kc = 32'h748f82ee; 57: Kc = 32'h78a5636f; 58: Kc = 32'h84c87814; 59: Kc = 32'h8cc70208;
     60: Kc = 32'h90befffa; 61: Kc = 32'ha4506ceb; 62: Kc = 32'hbef9a3f7; 63: Kc = 32'hc67178f2;
     default: Kc = 32'd0;
    endcase
  endfunction

  logic [31:0] T1, T2;
  always_comb begin
    T1 = h + BS1(e) + Ch(e,f,g) + Kc(t) + Wt;
    T2 = BS0(a) + Maj(a,b,c);
    a2 = T1 + T2;  b2 = a;  c2 = b;  d2 = c;
    e2 = d + T1;  f2 = e;  g2 = f;  h2 = g;
  end
endmodule

