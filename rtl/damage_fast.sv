// Fast version: a 34-stage pipeline. It accepts a new calculation every clock cycle.
//
// The only real divider is the one for defence: 23 div_step blocks with registers in
// between. The other divisors never change, so they become multiplications.
// model/src/shortcuts.rs has the same shortcuts, tested for every reachable input.
//
// If the answer at the end is not taken, the whole pipeline stops.
module damage_fast (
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
  localparam int STAGES = 34;
  localparam int SIDE_BITS = 14;     // the size of side_t below

  // Inputs that are needed after the divider travel alongside it.
  typedef struct packed {
    logic       no_power;
    logic       same_type;
    logic [1:0] effect1;
    logic [1:0] effect2;
    logic [7:0] random;
  } side_t;

  // One valid bit per stage. Bit 0 is stage 1, the top bit is the output.
  logic [STAGES-1:0] valid;
  logic move;                        // everything shifts one stage forward
  assign move      = !out_valid || out_ready;
  assign in_ready  = move;
  assign out_valid = valid[STAGES-1];

  always_ff @(posedge clk) begin
    if (!rst_n) valid <= '0;
    else if (move) valid <= {valid[STAGES-2:0], in_valid};
  end

  // ---- Stage 1: one-byte stats, doubled level
  logic [7:0] level_used, attack_used, defence_used;
  prepare u_prepare (.*);

  logic [7:0] level1, power1, attack1, defence1;
  side_t side1;
  always_ff @(posedge clk) if (move) begin
    level1   <= level_used;
    power1   <= power;
    attack1  <= attack_used;
    defence1 <= defence_used;
    // Same order as side_t. Yosys does not read the '{name: value} form.
    side1    <= {power == 8'd0, same_type, effect1, effect2, random};
  end

  // ---- Stage 2: 2 x level / 5 + 2, with 1/5 as 205/1024
  logic [16:0] fifth_product;
  assign fifth_product = {level1, 1'b0} * 8'd205;

  logic [6:0] term2;
  logic [7:0] power2, attack2, defence2;
  side_t side2;
  always_ff @(posedge clk) if (move) begin
    term2    <= fifth_product[16:10] + 7'd2;
    power2   <= power1;
    attack2  <= attack1;
    defence2 <= defence1;
    side2    <= side1;
  end

  // ---- Stage 3: times power
  logic [14:0] product3;
  logic [7:0] attack3, defence3;
  side_t side3;
  always_ff @(posedge clk) if (move) begin
    product3 <= term2 * power2;
    attack3  <= attack2;
    defence3 <= defence2;
    side3    <= side2;
  end

  // ---- Stage 4: times attack. This loads row 0 of the divider.
  // ---- Stages 5 to 27: divide by defence, one quotient bit per stage.
  logic [23:0][22:0] x;              // row n is the value after n division steps
  logic [23:0][ 7:0] rem;
  logic [23:0][ 7:0] div;
  // Plain bits, not side_t: Yosys gets the index of an array of structs wrong, and then
  // removes most of the design. scripts/gates.sh is there to catch that kind of thing.
  logic [23:0][SIDE_BITS-1:0] side;

  always_ff @(posedge clk) if (move) begin
    x[0]    <= product3 * attack3;
    rem[0]  <= 8'd0;
    div[0]  <= defence3;
    side[0] <= side3;
  end

  for (genvar n = 0; n < 23; n++) begin : g_div
    logic [7:0] rem_next;
    logic       quotient_bit;
    div_step u_step (
        .rem_in(rem[n]), .next_bit(x[n][22]), .divisor(div[n]),
        .rem_out(rem_next), .quotient_bit(quotient_bit)
    );
    always_ff @(posedge clk) if (move) begin
      x[n+1]    <= {x[n][21:0], quotient_bit};
      rem[n+1]  <= rem_next;
      div[n+1]  <= div[n];
      side[n+1] <= side[n];
    end
  end

  // ---- Stages 28 to 31: divide by 50 and cap at 997
  // Halve, then multiply by 5243/131072, just above 1/25. In one stage this was far too
  // slow, so the multiplication is split: 5243 = 81 * 64 + 59.

  // Stage 28: halve. Above 16 bits the answer is far over the cap, so cut to 65535 first.
  logic [14:0] half28;
  side_t side28;
  always_ff @(posedge clk) if (move) begin
    half28 <= (|x[23][22:16]) ? 15'h7FFF : x[23][15:1];
    side28 <= side[23];
  end

  // Stage 29: the two smaller multiplications
  logic [21:0] times81;
  logic [20:0] times59;
  side_t side29;
  always_ff @(posedge clk) if (move) begin
    times81 <= half28 * 7'd81;
    times59 <= half28 * 6'd59;
    side29  <= side28;
  end

  // Stage 30: put them together
  logic [27:0] product30;
  side_t side30;
  always_ff @(posedge clk) if (move) begin
    product30 <= {times81, 6'd0} + {7'd0, times59};
    side30    <= side29;
  end

  // Stage 31: drop 17 bits and cap
  logic [10:0] fiftieth;
  assign fiftieth = product30[27:17];
  logic [9:0] capped31;
  side_t side31;
  always_ff @(posedge clk) if (move) begin
    capped31 <= (fiftieth > 11'd997) ? 10'd997 : fiftieth[9:0];
    side31   <= side30;
  end

  // ---- Stage 32: + 2, same-type bonus, both type effects
  logic [12:0] finished;
  finish u_finish (
      .capped(capped31), .no_power(side31.no_power), .same_type(side31.same_type),
      .effect1(side31.effect1), .effect2(side31.effect2), .damage(finished)
  );

  logic [12:0] damage32;
  logic [ 7:0] random32;
  logic        no_power32;
  always_ff @(posedge clk) if (move) begin
    damage32   <= finished;
    random32   <= (finished > 13'd1) ? side31.random : 8'd255;  // x * 255 / 255 = x
    no_power32 <= side31.no_power;
  end

  // ---- Stage 33: times the random value
  logic [20:0] product33;
  logic        no_power33;
  always_ff @(posedge clk) if (move) begin
    product33  <= damage32 * random32;
    no_power33 <= no_power32;
  end

  // ---- Stage 34: divide by 255 with two additions
  logic [20:0] m;                    // product + 1, at most 1,527,961
  logic [20:0] inner;
  logic [20:0] outer;
  assign m     = product33 + 21'd1;
  assign inner = m + {8'd0, m[20:8]};
  assign outer = m + {8'd0, inner[20:8]};

  logic no_power34;
  always_ff @(posedge clk) if (move) begin
    damage     <= outer[20:8];
    no_power34 <= no_power33;
  end
  assign miss = (damage == 13'd0) && !no_power34;
endmodule
