`timescale 1ns/1ps

module tb_miner_single;
  // 100 MHz sim clock
  logic clk = 0;
  always #5 clk = ~clk;

  // DUT I/O
  logic rst, start, load_seed;
  logic [31:0] seed;
  logic found;
  logic [31:0] nonce_out;
  logic [255:0] hash_out;

  // Instantiate DUT
  miner_single #(
    .ZERO_BITS(16),
    .W0_CONST(32'h01020304),
    .W1_CONST(32'h11121314),
    .W2_CONST(32'h21222324)
  ) DUT (
    .clk(clk),
    .rst(rst),
    .start(start),
    .seed(seed),
    .load_seed(load_seed),
    .found(found),
    .nonce_out(nonce_out),
    .hash_out(hash_out)
  );

  // Declare counters BEFORE procedural code (ModelSim 10.5 requirement)
  integer cycles;
  integer max_cycles;

  // Reset + kick
  initial begin
    rst = 1;
    start = 0;
    seed = 32'h0000_0000;
    load_seed = 0;
    cycles = 0;
    max_cycles = 20000000; // adjust if needed

    repeat (5) @(posedge clk);
    rst = 0;

    // Optional: start from a different seed to speed up demo
    // load_seed = 1; seed = 32'h0000_2000; @(posedge clk); load_seed = 0;

    @(posedge clk);
    start = 1; @(posedge clk); start = 0;
  end

  // Monitor loop
  initial begin
    forever begin
      @(posedge clk);
      cycles = cycles + 1;

      if (found) begin
        $display("FOUND: nonce=0x%08h  hash=%064h  cycles=%0d",
                nonce_out, hash_out, cycles);
        #50 $display("Simulation paused (found) - use $stop to inspect waves");
        #1 $stop;    // pause simulation instead of exiting
      end


      if (cycles > max_cycles) begin
        $display("TIMEOUT: bump max_cycles or reduce ZERO_BITS or change seed/constants");
        #50 $finish;
      end
    end
  end

endmodule

