// Core with W0 registered (Wt_q) and direct Wt for t>=1 to avoid off-by-one
module sha256_core(
  input               clk,
  input               rst,
  input               start,            // 1-cycle pulse
  input       [511:0] block,            // big-endian padded block
  output logic        ready,
  output logic [255:0] digest
);
  // Initial hash values
  localparam logic [31:0] IV0=32'h6a09e667, IV1=32'hbb67ae85, IV2=32'h3c6ef372, IV3=32'ha54ff53a;
  localparam logic [31:0] IV4=32'h510e527f, IV5=32'h9b05688c, IV6=32'h1f83d9ab, IV7=32'h5be0cd19;

  typedef enum logic [2:0] {IDLE, PREP1, PREP2, RUN, DONE} st_t;
  st_t st;

  logic [31:0] a,b,c,d,e,f,g,h;
  logic [31:0] H0,H1,H2,H3,H4,H5,H6,H7;
  logic  [5:0] t;

  // schedule & round signals
  logic [31:0] Wt;       // combinational from schedule for current t
  logic [31:0] Wt_q;     // registered W0 only
  logic [31:0] Wfeed;    // what the round actually uses
  logic [31:0] an,bn,cn,dn,en,fn,gn,hn;
  logic        load_sched;

  sha256_schedule S(.clk(clk),.rst(rst),.load(load_sched),.block(block),.t(t),.Wt(Wt));

  // *** FEED MUX: t==0 uses registered W0; otherwise use combinational Wt ***
  always_comb begin
    if (t == 6'd0) Wfeed = Wt_q;
    else           Wfeed = Wt;
  end

    sha256_round R(
    .clk(clk), .rst(rst), .t(t),
    .Wt( (t==6'd0) ? Wt_q : Wt ),  // <? inline mux: W0 comes from Wt_q, others from Wt
    .a(a),.b(b),.c(c),.d(d),.e(e),.f(f),.g(g),.h(h),
    .a2(an),.b2(bn),.c2(cn),.d2(dn),.e2(en),.f2(fn),.g2(gn),.h2(hn)
  );


  // *** Capture W0 once in PREP2; DO NOT update in RUN ***
  always_ff @(posedge clk or posedge rst) begin
    if (rst) Wt_q <= 32'd0;
    else if (st==PREP2) Wt_q <= Wt;  // latch W0
  end

  // FSM
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      st <= IDLE; t <= 6'd0; ready <= 1'b0; load_sched <= 1'b0;
      H0<=IV0; H1<=IV1; H2<=IV2; H3<=IV3; H4<=IV4; H5<=IV5; H6<=IV6; H7<=IV7;
      a<=32'd0; b<=32'd0; c<=32'd0; d<=32'd0; e<=32'd0; f<=32'd0; g<=32'd0; h<=32'd0;
    end else begin
      unique case (st)
        IDLE: begin
          ready <= 1'b0; load_sched <= 1'b0;
          if (start) begin
            a<=IV0; b<=IV1; c<=IV2; d<=IV3; e<=IV4; f<=IV5; g<=IV6; h<=IV7;
            t <= 6'd0;
            load_sched <= 1'b1;     // preload W[0..15]
            st <= PREP1;
          end
        end

        PREP1: begin
          load_sched <= 1'b0;        // settle #1
          st <= PREP2;
        end

        PREP2: begin
          // rising edge here captures W0 into Wt_q
          st <= RUN;
        end

        RUN: begin
          // compute round using Wfeed
          a <= an; b <= bn; c <= cn; d <= dn; e <= en; f <= fn; g <= gn; h <= hn;
          if (t == 6'd63) begin
            H0 <= H0 + an; H1 <= H1 + bn; H2 <= H2 + cn; H3 <= H3 + dn;
            H4 <= H4 + en; H5 <= H5 + fn; H6 <= H6 + gn; H7 <= H7 + hn;
            digest <= {H0+an, H1+bn, H2+cn, H3+dn, H4+en, H5+fn, H6+gn, H7+hn};
            ready  <= 1'b1;
            st <= DONE;
          end else begin
            t <= t + 6'd1;           // next round
          end
        end

        DONE: if (!start) st <= IDLE;
      endcase
    end
  end
endmodule

