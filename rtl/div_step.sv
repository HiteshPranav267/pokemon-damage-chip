// One line of long division in binary: bring down the next bit, and subtract the
// divisor if it fits. Combinational. The small version uses one of these 23 times.
// The fast version has 23 of them in a row.
module div_step (
    input  logic [7:0] rem_in,      // always smaller than the divisor
    input  logic       next_bit,
    input  logic [7:0] divisor,
    output logic [7:0] rem_out,
    output logic       quotient_bit
);
  logic [8:0] brought_down;
  logic [9:0] difference;           // one extra bit on top, which becomes the borrow

  assign brought_down = {rem_in, next_bit};
  assign difference   = {1'b0, brought_down} - {2'b00, divisor};
  assign quotient_bit = ~difference[9];
  assign rem_out      = quotient_bit ? difference[7:0] : brought_down[7:0];
endmodule
