// uart_tx.sv -- simple 8N1 transmitter with one-byte strobe
module uart_tx #(
  parameter int CLK_HZ = 27_000_000,
  parameter int BAUD   = 115200
)(
  input  logic clk,
  input  logic rst,

  // strobe this high for 1 clk with 'data' valid to send a byte
  input  logic       send,
  input  logic [7:0] data,

  output logic       busy,     // 1 while actively sending
  output logic       tx        // UART line (idle=1)
);
  localparam int CLKS_PER_BIT = CLK_HZ / BAUD;

  typedef enum logic [2:0] {IDLE, START, DATA, STOP} st_t;
  st_t st;

  logic [$clog2(CLKS_PER_BIT)-1:0] bitclk;
  logic [2:0]                      bit_idx;
  logic [7:0]                      shreg;

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      st     <= IDLE;
      tx     <= 1'b1;   // idle high
      busy   <= 1'b0;
      bitclk <= '0;
      bit_idx<= '0;
      shreg  <= 8'h00;
    end else begin
      case (st)
        IDLE: begin
          tx   <= 1'b1;
          busy <= 1'b0;
          bitclk <= '0;
          bit_idx<= '0;
          if (send) begin
            shreg <= data;
            busy  <= 1'b1;
            st    <= START;
          end
        end
        START: begin
          tx <= 1'b0; // start bit
          if (bitclk == CLKS_PER_BIT-1) begin
            bitclk <= '0;
            st <= DATA;
          end else begin
            bitclk <= bitclk + 1;
          end
        end
        DATA: begin
          tx <= shreg[0];
          if (bitclk == CLKS_PER_BIT-1) begin
            bitclk <= '0;
            shreg  <= {1'b0, shreg[7:1]};
            if (bit_idx == 3'd7) begin
              bit_idx <= '0;
              st <= STOP;
            end else begin
              bit_idx <= bit_idx + 1;
            end
          end else begin
            bitclk <= bitclk + 1;
          end
        end
        STOP: begin
          tx <= 1'b1; // stop bit
          if (bitclk == CLKS_PER_BIT-1) begin
            bitclk <= '0;
            st   <= IDLE;
          end else begin
            bitclk <= bitclk + 1;
          end
        end
      endcase
    end
  end
endmodule
