// ============================================================================
// miner_single.sv  --  Single-pass SHA-256 nonce scanner (nonce at W3)
// Difficulty = leading ZERO_BITS of digest must be 0 (big-endian).
// Builds a valid 1-block message: 48 data bytes + 0x80 + zeros + length=0x180.
// ============================================================================

module miner_single #(
  parameter int ZERO_BITS = 16,
  parameter logic [31:0] W0_CONST = 32'h01020304,
  parameter logic [31:0] W1_CONST = 32'h11121314,
  parameter logic [31:0] W2_CONST = 32'h21222324
)(
  input  logic        clk,
  input  logic        rst,
  input  logic        start,                    // pulse to (re)start
  input  logic [31:0] seed,                     // initial nonce
  input  logic        load_seed,                // pulse to load seed
  output logic        found,                    // pulse when hit
  output logic [31:0] nonce_out,                // winning nonce
  output logic [255:0] hash_out                 // winning digest (BE)
);

  // --------------------------
  // Declarations (before use)
  // --------------------------
  logic        advance_nonce;                   // <? declare before any use
  logic [31:0] nonce;

  // BE helper
  function automatic logic [31:0] be32(input logic [31:0] x);
    return {x[7:0], x[15:8], x[23:16], x[31:24]};
  endfunction

  // --------------------------
  // Nonce counter
  // --------------------------
  always_ff @(posedge clk or posedge rst) begin
    if (rst)              nonce <= 32'd0;
    else if (load_seed)   nonce <= seed;
    else if (advance_nonce) nonce <= nonce + 32'd1;
  end

  // --------------------------
  // Make padded 512-bit block
  // --------------------------
  logic [511:0] block;

  function automatic logic [511:0] make_block(input logic [31:0] nonce_native);
    logic [31:0] W [0:15];
    begin
      W[0]  = W0_CONST;
      W[1]  = W1_CONST;
      W[2]  = W2_CONST;
      W[3]  = be32(nonce_native);
      W[4]  = 32'h00000000;
      W[5]  = 32'h00000000;
      W[6]  = 32'h00000000;
      W[7]  = 32'h00000000;
      W[8]  = 32'h00000000;
      W[9]  = 32'h00000000;
      W[10] = 32'h00000000;
      W[11] = 32'h00000000;
      W[12] = 32'h80000000;   // 0x80 then zeros
      W[13] = 32'h00000000;
      W[14] = 32'h00000000;
      W[15] = 32'h00000180;   // 48 bytes * 8
      return {
        W[0],  W[1],  W[2],  W[3],
        W[4],  W[5],  W[6],  W[7],
        W[8],  W[9],  W[10], W[11],
        W[12], W[13], W[14], W[15]
      };
    end
  endfunction

  // --------------------------
  // Core wiring
  // --------------------------
  logic        core_start, core_ready;
  logic [255:0] digest;

  sha256_core U_CORE (
    .clk   (clk),
    .rst   (rst),
    .start (core_start),
    .block (block),
    .ready (core_ready),
    .digest(digest)
  );

  // --------------------------
  // Difficulty check
  // --------------------------
  function automatic logic meets_target(input logic [255:0] h);
    int i; logic ok;
    begin
      ok = 1'b1;
      for (i = 255; i >= 256 - ZERO_BITS; i--) begin
        if (h[i] !== 1'b0) ok = 1'b0;
      end
      return ok;
    end
  endfunction

  // --------------------------
  // FSM
  // --------------------------
  typedef enum logic [2:0] {IDLE, LOAD, RUN, CHECK, REPORT} st_t;
  st_t st, st_n;

  // sequential
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      st <= IDLE;
      core_start <= 1'b0;
      found <= 1'b0;
      hash_out <= '0;
      nonce_out <= '0;
      block <= '0;
    end else begin
      st <= st_n;
      core_start <= 1'b0;
      found <= 1'b0;

      unique case (st)
        IDLE: ; // wait for start
        LOAD: begin
          block <= make_block(nonce);
          core_start <= 1'b1;       // pulse
        end
        RUN: begin
          if (core_ready) hash_out <= digest;
        end
        CHECK: begin
          if (meets_target(digest)) begin
            nonce_out <= nonce;
            found <= 1'b1;
          end
        end
        REPORT: ; // hold until next start
      endcase
    end
  end

  // combinational next-state + nonce control
  always_comb begin
    st_n = st;
    advance_nonce = 1'b0;
    unique case (st)
      IDLE:   if (start)            st_n = LOAD;
      LOAD:                          st_n = RUN;
      RUN:    if (core_ready)        st_n = CHECK;
      CHECK:  if (meets_target(digest)) st_n = REPORT;
              else begin
                st_n = LOAD;
                advance_nonce = 1'b1;   // try next nonce
              end
      REPORT: if (start)             st_n = LOAD;
      default:                       st_n = IDLE;
    endcase
  end

endmodule

