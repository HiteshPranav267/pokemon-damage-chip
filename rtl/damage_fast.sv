// Fast version: a 37-stage pipeline with a waiting room for answers at the end. It accepts
// a new calculation every clock cycle.
//
// The only real divider is the one for defence: 23 div_step blocks with registers in
// between. The other divisors never change, so they become multiplications.
// model/src/shortcuts.rs has the same shortcuts, tested for every reachable input.
//
// The pipeline never stops. An earlier version stopped every register when the answer was
// not taken, but one wire that has to reach 1,600 registers was too slow for 100 MHz.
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
  localparam int STAGES = 37;
  localparam int SIDE_BITS = 14;     // the size of side_t below

  // Inputs that are needed after the divider travel alongside it.
  typedef struct packed {
    logic       no_power;
    logic       same_type;
    logic [1:0] effect1;
    logic [1:0] effect2;
    logic [7:0] random;
  } side_t;

  // How many calculations have been let in and not yet handed over. There is room for
  // ROOM answers in the waiting room, so never let in more than that.
  // 40 is just enough: one calculation spends 39 cycles inside.
  localparam int ROOM = 40;
  logic [5:0] in_flight;
  logic accept, hand_over;
  assign in_ready  = (in_flight < 6'(ROOM));
  assign accept    = in_valid && in_ready;
  assign hand_over = out_valid && out_ready;

  // One valid bit per stage: is there a real calculation here, or an empty slot?
  logic [STAGES-1:0] valid;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      in_flight <= '0;
      valid  <= '0;
    end else begin
      if (accept && !hand_over) in_flight <= in_flight + 1'b1;
      if (hand_over && !accept) in_flight <= in_flight - 1'b1;
      valid <= {valid[STAGES-2:0], accept};
    end
  end

  // ---- Stage 1: one-byte stats, doubled level
  logic [7:0] level_used, attack_used, defence_used;
  prepare u_prepare (.*);

  logic [7:0] level1, power1, attack1, defence1;
  side_t side1;
  always_ff @(posedge clk) begin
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
  always_ff @(posedge clk) begin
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
  always_ff @(posedge clk) begin
    product3 <= term2 * power2;
    attack3  <= attack2;
    defence3 <= defence2;
    side3    <= side2;
  end

  // ---- Stages 4 and 5: times attack. One stage multiplies by the top and bottom half of
  // attack, the next adds the two. The sum loads row 0 of the divider.
  logic [18:0] top4, bottom4;
  logic [ 7:0] defence4;
  side_t side4;
  always_ff @(posedge clk) begin
    top4     <= product3 * attack3[7:4];
    bottom4  <= product3 * attack3[3:0];
    defence4 <= defence3;
    side4    <= side3;
  end

  // ---- Stages 6 to 28: divide by defence, one quotient bit per stage.
  logic [23:0][22:0] x;              // row n is the value after n division steps
  logic [23:0][ 7:0] rem;
  logic [23:0][ 7:0] div;
  // Plain bits, not side_t: Yosys gets the index of an array of structs wrong, and then
  // removes most of the design. scripts/gates.sh is there to catch that kind of thing.
  logic [23:0][SIDE_BITS-1:0] side;

  always_ff @(posedge clk) begin
    x[0]    <= {top4, 4'd0} + {4'd0, bottom4};
    rem[0]  <= 8'd0;
    div[0]  <= defence4;
    side[0] <= side4;
  end

  for (genvar n = 0; n < 23; n++) begin : g_div
    logic [7:0] rem_next;
    logic       quotient_bit;
    div_step u_step (
        .rem_in(rem[n]), .next_bit(x[n][22]), .divisor(div[n]),
        .rem_out(rem_next), .quotient_bit(quotient_bit)
    );
    always_ff @(posedge clk) begin
      x[n+1]    <= {x[n][21:0], quotient_bit};
      rem[n+1]  <= rem_next;
      div[n+1]  <= div[n];
      side[n+1] <= side[n];
    end
  end

  // ---- Stages 29 to 32: divide by 50 and cap at 997
  // Halve, then multiply by 5243/131072, just above 1/25. In one stage this was far too
  // slow, so the multiplication is split: 5243 = 82 * 64 - 5.

  // Stage 29: halve. Above 16 bits the answer is far over the cap, so cut to 65535 first.
  logic [14:0] half29;
  side_t side29;
  always_ff @(posedge clk) begin
    half29 <= (|x[23][22:16]) ? 15'h7FFF : x[23][15:1];
    side29 <= side[23];
  end

  // Stage 30: the two smaller multiplications
  logic [21:0] times82;
  logic [17:0] times5;
  side_t side30;
  always_ff @(posedge clk) begin
    times82 <= half29 * 7'd82;
    times5  <= half29 * 3'd5;
    side30  <= side29;
  end

  // Stage 31: put them together
  logic [27:0] product31;
  side_t side31;
  always_ff @(posedge clk) begin
    product31 <= {times82, 6'd0} - {10'd0, times5};
    side31    <= side30;
  end

  // Stage 32: drop 17 bits and cap
  logic [10:0] fiftieth;
  assign fiftieth = product31[27:17];
  logic [9:0] capped32;
  side_t side32;
  always_ff @(posedge clk) begin
    capped32 <= (fiftieth > 11'd997) ? 10'd997 : fiftieth[9:0];
    side32   <= side31;
  end

  // ---- Stage 33: + 2, same-type bonus, both type effects
  logic [12:0] finished;
  finish u_finish (
      .capped(capped32), .no_power(side32.no_power), .same_type(side32.same_type),
      .effect1(side32.effect1), .effect2(side32.effect2), .damage(finished)
  );

  logic [12:0] damage33;
  logic [ 7:0] random33;
  logic        no_power33;
  always_ff @(posedge clk) begin
    damage33   <= finished;
    random33   <= (finished > 13'd1) ? side32.random : 8'd255;  // x * 255 / 255 = x
    no_power33 <= side32.no_power;
  end

  // ---- Stages 34 and 35: times the random value, in two halves like attack.
  // The + 1 is the first part of dividing by 255.
  logic [16:0] top34, bottom34;
  logic        no_power34;
  always_ff @(posedge clk) begin
    top34      <= damage33 * random33[7:4];
    bottom34   <= damage33 * random33[3:0];
    no_power34 <= no_power33;
  end

  logic [20:0] m35;                  // at most 5992 * 255 + 1 = 1,527,961
  logic        no_power35;
  always_ff @(posedge clk) begin
    m35        <= {top34, 4'd0} + {4'd0, bottom34} + 21'd1;
    no_power35 <= no_power34;
  end

  // ---- Stages 36 and 37: divide by 255, one addition each
  logic [20:0] inner36, m36;
  logic        no_power36;
  always_ff @(posedge clk) begin
    inner36    <= m35 + {8'd0, m35[20:8]};
    m36        <= m35;
    no_power36 <= no_power35;
  end

  logic [20:0] outer;
  assign outer = m36 + {8'd0, inner36[20:8]};

  logic [12:0] damage37;
  logic no_power37;
  always_ff @(posedge clk) begin
    damage37   <= outer[20:8];
    no_power37 <= no_power36;
  end

  // ---- The waiting room
  answer_fifo #(.DEPTH(40)) u_fifo (
      .clk(clk), .rst_n(rst_n),
      .write(valid[STAGES-1]),
      .write_data({(damage37 == 13'd0) && !no_power37, damage37}),
      .out_valid(out_valid), .out_ready(out_ready),
      .out_data({miss, damage})
  );
endmodule
