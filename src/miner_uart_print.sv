// miner_uart_print.sv : Print "FOUND <8-hex nonce> <64-hex hash>\r\n" over uart_tx
module miner_uart_print #(
  parameter int CLK_HZ = 27_000_000,
  parameter int BAUD   = 115200
)(
  input  logic        clk,
  input  logic        rst,

  // event + payload from miner
  input  logic        found,        // 1-cycle pulse
  input  logic [31:0] nonce,
  input  logic [255:0] hash,

  // UART
  output logic        tx,
  output logic        busy          // 1 while printing a line
);

  // --- nibble -> ASCII ---
  function automatic logic [7:0] hex4_to_ascii(input logic [3:0] v);
    hex4_to_ascii = (v < 10) ? (8'h30 + v[3:0]) : (8'h41 + v[3:0] - 10); // 0..9, A..F
  endfunction

  // message layout: "FOUND " + 8 + " " + 64 + "\r\n"
  localparam int N_PREFIX = 6;    // F O U N D <space>
  localparam int N_NONCE  = 8;
  localparam int N_SPACE  = 1;
  localparam int N_HASH   = 64;
  localparam int N_TAIL   = 2;    // \r \n
  localparam int N_TOTAL  = N_PREFIX + N_NONCE + N_SPACE + N_HASH + N_TAIL;

  // captured values
  logic [31:0]  nonce_q;
  logic [255:0] hash_q;

  // index into the output stream
  logic [$clog2(N_TOTAL):0] idx;
  logic printing;

  // derive current char from idx
  logic [7:0] ch;
  int k;

  function automatic logic [3:0] nonce_nib_at(input logic [31:0] x, input int i);
    // i: 0..7 (0 = MS hex nibble)
    nonce_nib_at = x[31 - 4*i -: 4];
  endfunction

  function automatic logic [3:0] hash_nib_at(input logic [255:0] x, input int i);
    // i: 0..63 (0 = MS hex nibble)
    hash_nib_at = x[255 - 4*i -: 4];
  endfunction

  always_comb begin
    if (idx < 6) begin
      case (idx)
        0: ch = "F";
        1: ch = "O";
        2: ch = "U";
        3: ch = "N";
        4: ch = "D";
        5: ch = " ";
        default: ch = "?";
      endcase
    end else if (idx < 6+8) begin
      k  = idx - 6;
      ch = hex4_to_ascii( nonce_nib_at(nonce_q, k) );
    end else if (idx == 6+8) begin
      ch = " ";
    end else if (idx < 6+8+1+64) begin
      k  = idx - (6+8+1);
      ch = hex4_to_ascii( hash_nib_at(hash_q, k) );
    end else if (idx == N_TOTAL-2) begin
      ch = 8'h0D; // \r
    end else begin
      ch = 8'h0A; // \n
    end
  end

  // UART instance (matches your uart_tx.sv)
  logic tx_send;
  logic [7:0] tx_data;
  logic tx_busy;

  uart_tx #(.CLK_HZ(CLK_HZ), .BAUD(BAUD)) UTX (
    .clk  (clk),
    .rst  (rst),
    .send (tx_send),
    .data (tx_data),
    .busy (tx_busy),
    .tx   (tx)
  );

  assign busy = printing;

  // sequencer
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      printing <= 1'b0;
      idx      <= '0;
      tx_send  <= 1'b0;
      tx_data  <= 8'h00;
    end else begin
      tx_send <= 1'b0; // default

      if (!printing) begin
        if (found) begin
          nonce_q  <= nonce;
          hash_q   <= hash;
          printing <= 1'b1;
          idx      <= '0;
        end
      end else begin
        if (!tx_busy) begin
          tx_data <= ch;
          tx_send <= 1'b1;           // 1-cycle strobe
          if (idx == N_TOTAL-1) begin
            idx      <= '0;
            printing <= 1'b0;
          end else begin
            idx <= idx + 1;
          end
        end
      end
    end
  end

endmodule
