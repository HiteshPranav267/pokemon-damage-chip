// From the capped value to the damage before the random step.
// Combinational, and no real multiplier or divider: every factor here is a shift.
// Shared by the small and the fast version.
module finish (
    input  logic [ 9:0] capped,     // 0 to 997
    input  logic        no_power,   // the move does no damage at all
    input  logic        same_type,
    input  logic [ 1:0] effect1,    // 0: x0, 1: x0.5, 2: x1, 3: x2
    input  logic [ 1:0] effect2,
    output logic [12:0] damage      // 0 to 5992
);
  logic [ 9:0] base;     // 2 to 999
  logic [10:0] boosted;  // up to 1498
  logic [11:0] first;    // up to 2996

  assign base    = capped + 10'd2;
  assign boosted = {1'b0, base} + (same_type ? {2'b00, base[9:1]} : 11'd0);

  always_comb begin
    unique case (effect1)
      2'd0: first = 12'd0;
      2'd1: first = {2'b00, boosted[10:1]};
      2'd2: first = {1'b0, boosted};
      2'd3: first = {boosted, 1'b0};
    endcase

    unique case (effect2)
      2'd0: damage = 13'd0;
      2'd1: damage = {2'b00, first[11:1]};
      2'd2: damage = {1'b0, first};
      2'd3: damage = {first, 1'b0};
    endcase

    if (no_power) damage = 13'd0;
  end
endmodule
