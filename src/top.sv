// top.sv — Tang Nano 9K bring-up for miner_single (seed/load_seed API)
// Clock: external 27 MHz on pad 52 (see top.cst)
// Reset: external active-low rst_n (plus POR)
// LED0: heartbeat
// LED1: blinks while scanning, latches ON when a hit is found

module top #(
  parameter LED_ACTIVE_LOW = 1'b1,   // many Tang boards use active-LOW LEDs
  parameter ZERO_BITS      = 8,      // make hits fast for bring-up (change back to 16 later)
  // demo constants fed to W1..W3 inside miner_single
  parameter [31:0] W0_CONST = 32'h0102_0304,
  parameter [31:0] W1_CONST = 32'h1112_1314,
  parameter [31:0] W2_CONST = 32'h2122_2324
)(
  input  wire        clk_27,   // pad 52
  input  wire        rst_n,    // external reset, active-low (map to 3V3 pad with pull-up)
  output reg         led0,     // heartbeat
  output reg         led1,      // scan blink OR hit latched
  output wire        uart_tx  // uart transmitter for esp8266 data transmission
);

  // ----------------------------
  // Power-on reset (POR)
  // ----------------------------
  reg [15:0] por_cnt = 16'd0;
  reg        por_rst = 1'b1;
  always @(posedge clk_27 or negedge rst_n) begin
    if (!rst_n) begin
      por_cnt <= 16'd0;
      por_rst <= 1'b1;
    end else begin
      if (por_cnt != 16'hFFFF) begin
        por_cnt <= por_cnt + 16'd1;
        por_rst <= 1'b1;
      end else begin
        por_rst <= 1'b0;
      end
    end
  end

  // Global reset
  wire rst = por_rst | (~rst_n);

  // ----------------------------
  // Heartbeat (~0.8 Hz from 27 MHz using div[24])
  // ----------------------------
  reg  [24:0] div = 25'd0;
  wire        hb  = div[24];
  always @(posedge clk_27) begin
    if (rst) div <= 25'd0;
    else     div <= div + 25'd1;
  end

  // ----------------------------
  // Miner control FSM (BOOT → KICK → SCAN → REPORT)
  // ----------------------------
  localparam [1:0] ST_BOOT=2'd0, ST_KICK=2'd1, ST_SCAN=2'd2, ST_REPORT=2'd3;
  reg [1:0] mst = ST_BOOT;

  reg         start     = 1'b0;
  reg         load_seed = 1'b0;
  wire        found;
  reg  [31:0] seed      = 32'd0;
  wire [31:0] nonce_out;
  wire [255:0] hash_out;

  // Scan-activity blinker (LED1 blinks while scanning; latches on hit)
  reg [22:0] sb_cnt = 23'd0;
  reg        scan_blink = 1'b0;

  always @(posedge clk_27) begin
    if (rst) begin
      mst         <= ST_BOOT;
      start       <= 1'b0;
      load_seed   <= 1'b0;
      seed        <= 32'h0000_0000;
      sb_cnt      <= 23'd0;
      scan_blink  <= 1'b0;
    end else begin
      // default deassert
      start     <= 1'b0;
      load_seed <= 1'b0;

      // FSM
      case (mst)
        ST_BOOT: begin
          load_seed <= 1'b1;          // load initial seed
          mst       <= ST_KICK;
        end

        ST_KICK: begin
          start <= 1'b1;              // one-cycle start pulse
          mst   <= ST_SCAN;
        end

        ST_SCAN: begin
          if (found) mst <= ST_REPORT;
        end

        ST_REPORT: begin
          // demo: bump seed and continue scanning
          load_seed <= 1'b1;
          seed      <= nonce_out + 32'd1;
          start     <= 1'b1;
          mst       <= ST_SCAN;
        end

        default: mst <= ST_BOOT;
      endcase

      // scan-activity ticker (~0.15 s at 27 MHz)
      if (mst == ST_SCAN) begin
        sb_cnt <= sb_cnt + 23'd1;
        if (sb_cnt == 23'd4_000_000) begin
          sb_cnt     <= 23'd0;
          scan_blink <= ~scan_blink;
        end
      end else begin
        sb_cnt     <= 23'd0;
        scan_blink <= 1'b0;
      end
    end
  end

  // ----------------------------
  // Miner instance (matches your miner_single ports)
  // ----------------------------
  miner_single #(
    .ZERO_BITS (ZERO_BITS),
    .W0_CONST  (W0_CONST),
    .W1_CONST  (W1_CONST),
    .W2_CONST  (W2_CONST)
  ) U_MINER (
    .clk        (clk_27),
    .rst        (rst),
    .start      (start),
    .seed       (seed),
    .load_seed  (load_seed),
    .found      (found),
    .nonce_out  (nonce_out),
    .hash_out   (hash_out)
  );

  // UART print on each found event
  wire uart_busy;
  miner_uart_print #(
    .CLK_HZ (27_000_000),
    .BAUD   (115200)
  ) UPRINT (
    .clk   (clk_27),
    .rst   (rst),
    .found (found),
    .nonce (nonce_out),
    .hash  (hash_out),
    .tx    (uart_tx),
    .busy  (uart_busy)
  );


  // ----------------------------
  // LEDs (invert if active-low)
  // ----------------------------
  reg found_latched = 1'b0;
  always @(posedge clk_27) begin
    if (rst)        found_latched <= 1'b0;
    else if (found) found_latched <= 1'b1;
  end

  wire led0_raw = hb;
  wire led1_raw = (found_latched | scan_blink);

  always @* begin
    led0 = (LED_ACTIVE_LOW) ? ~led0_raw :  led0_raw;
    led1 = (LED_ACTIVE_LOW) ? ~led1_raw :  led1_raw;
  end

endmodule
