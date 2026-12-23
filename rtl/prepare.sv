// Squeezes both stats into one byte and doubles the level on a critical hit.
// Combinational. Shared by the small and the fast version.
module prepare (
    input  logic [6:0] level,
    input  logic       critical,
    input  logic [9:0] attack,
    input  logic [9:0] defence,
    output logic [7:0] level_used,
    output logic [7:0] attack_used,
    output logic [7:0] defence_used
);
  logic too_big;
  logic [7:0] a, d;

  // Above 255 means one of the top two bits is set.
  assign too_big = (|attack[9:8]) | (|defence[9:8]);

  // Dividing by 4 is dropping two bits, so this is only wiring and a multiplexer.
  assign a = too_big ? attack[9:2] : attack[7:0];
  assign d = too_big ? defence[9:2] : defence[7:0];

  // 0 becomes 1. The game does this for attack only. For defence it is our own rule,
  // because the game would divide by zero here and hang.
  assign attack_used  = (a == 8'd0) ? 8'd1 : a;
  assign defence_used = (d == 8'd0) ? 8'd1 : d;

  assign level_used = critical ? {level, 1'b0} : {1'b0, level};
endmodule
