// Small version: one 1-bit-per-cycle multiplier and one 1-bit-per-cycle divider,
// shared by seven operations. One calculation at a time.
//
// It works for 123 clock cycles, always. From the clock edge that accepts the inputs to
// the edge that can hand over the answer is 124 edges. (The fast version needs 37.)
// model/src/machine.rs is the same machine in Rust, and is compared cycle by cycle.
//
// Inputs must be in range (level 1-100, stats 1-999, random 217-255). Outside that the
// answer is meaningless, but the block still finishes and never hangs.
module damage_small (
    input  logic        clk,
    input  logic        rst_n,      // synchronous, active low

    input  logic        in_valid,
    output logic        in_ready,
    input  logic [ 6:0] level,
    input  logic [ 7:0] power,
    input  logic [ 9:0] attack,
    input  logic [ 9:0] defence,
    input  logic        critical,
    input  logic        same_type,
    input  logic [ 1:0] effect1,    // 0: x0, 1: x0.5, 2: x1, 3: x2. Applied first
    input  logic [ 1:0] effect2,
    input  logic [ 7:0] random,

    output logic        out_valid,
    input  logic        out_ready,
    output logic [12:0] damage,
    output logic        miss        // the type effects brought the damage to 0
);
  typedef enum logic [2:0] {IDLE, MUL, DIV, LOAD, FINISH, DONE} state_t;
  state_t state;

  logic [2:0] step;       // which of the seven operations
  logic [4:0] count;      // cycles left in this operation
  logic [22:0] x, prod;   // value being worked on, product being built
  logic [7:0] rem, op;    // running remainder, and what we multiply or divide by

  // Inputs that are still needed later.
  logic [7:0] power_q, attack_q, defence_q, random_q;
  logic       same_type_q;
  logic [1:0] effect1_q, effect2_q;

  logic [7:0] level_used, attack_used, defence_used;
  prepare u_prepare (.*);

  logic [7:0] rem_next;
  logic       quotient_bit;
  div_step u_div (
      .rem_in(rem), .next_bit(x[22]), .divisor(op),
      .rem_out(rem_next), .quotient_bit(quotient_bit)
  );

  logic [ 9:0] capped;
  logic [12:0] finished;
  logic        no_power;
  assign no_power = (power_q == 8'd0);
  assign capped   = (x > 23'd997) ? 10'd997 : x[9:0];
  // The cap and the rest are done in two separate cycles (LOAD, then FINISH). In one cycle
  // the path was too long for 100 MHz at the slow corner. See docs/notes.md, stage 5.
  finish u_finish (
      .capped(x[9:0]), .no_power(no_power), .same_type(same_type_q),
      .effect1(effect1_q), .effect2(effect2_q), .damage(finished)
  );

  assign in_ready  = (state == IDLE);
  assign out_valid = (state == DONE);
  assign damage    = x[12:0];
  assign miss      = (x[12:0] == 13'd0) && !no_power;

  // Control
  always_ff @(posedge clk) begin
    if (!rst_n) state <= IDLE;
    else begin
      unique case (state)
        IDLE: if (in_valid) state <= DIV;
        MUL, DIV: if (count == 5'd0) state <= (step == 3'd6) ? DONE : LOAD;
        // Steps 1, 2 and 5 multiply. The rest divide.
        LOAD: state <= (step == 3'd4) ? FINISH : (step == 3'd0 || step == 3'd1) ? MUL : DIV;
        FINISH: state <= MUL;
        DONE: if (out_ready) state <= IDLE;
        default: state <= IDLE;
      endcase
    end
  end

  // Datapath: every register is loaded before it is used, so it needs no reset. "step" gets
  // one anyway: without it, a simulation of the finished netlist never sees it as known.
  always_ff @(posedge clk) begin
    unique case (state)
      IDLE: begin
        power_q     <= power;
        attack_q    <= attack_used;
        defence_q   <= defence_used;
        random_q    <= random;
        same_type_q <= same_type;
        effect1_q   <= effect1;
        effect2_q   <= effect2;
        // Step 0: 2 x level / 5
        step  <= 3'd0;
        count <= 5'd22;
        x     <= {14'd0, level_used, 1'b0};
        prod  <= 23'd0;
        rem   <= 8'd0;
        op    <= 8'd5;
      end

      // Top bit of op first: double what we have, and add x if the bit is 1.
      MUL: begin
        prod <= {prod[21:0], 1'b0} + (op[7] ? x : 23'd0);
        op   <= {op[6:0], 1'b0};
        if (count != 5'd0) count <= count - 5'd1;
      end

      // x empties from the top while the quotient fills it from the bottom.
      DIV: begin
        rem <= rem_next;
        x   <= {x[21:0], quotient_bit};
        if (count != 5'd0) count <= count - 5'd1;
      end

      LOAD: begin
        if (step != 3'd4) step <= step + 3'd1;
        prod  <= 23'd0;
        rem   <= 8'd0;
        count <= 5'd22;
        unique case (step)
          3'd0: begin x <= x + 23'd2; op <= power_q; count <= 5'd7; end
          3'd1: begin x <= prod; op <= attack_q; count <= 5'd7; end
          3'd2: begin x <= prod; op <= defence_q; end
          3'd3: op <= 8'd50;
          3'd4: x <= {13'd0, capped};
          default: begin x <= prod; op <= 8'd255; end
        endcase
      end

      FINISH: begin
        step  <= step + 3'd1;
        x     <= {10'd0, finished};
        // Damage 0 and 1 skip the random step. Using 255 gives x * 255 / 255 = x.
        op    <= (finished > 13'd1) ? random_q : 8'd255;
        count <= 5'd7;
      end

      default: ;  // DONE: hold everything until the answer is taken
    endcase

    if (!rst_n) step <= 3'd0;
  end
endmodule
