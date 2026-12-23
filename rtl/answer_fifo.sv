// A waiting room for finished answers. First in, first out.
//
// There is no "full" output. The fast version counts how many calculations it has let in
// and never lets in more than fit here, so a write always finds a free place.
module answer_fifo #(
    parameter int DEPTH = 40
) (
    input  logic        clk,
    input  logic        rst_n,      // synchronous, active low
    input  logic        write,
    input  logic [13:0] write_data,
    output logic        out_valid,
    input  logic        out_ready,
    output logic [13:0] out_data
);
  localparam int PTR_BITS = $clog2(DEPTH);
  localparam logic [PTR_BITS-1:0] LAST = PTR_BITS'(DEPTH - 1);

  logic [DEPTH-1:0][13:0] store;
  logic [PTR_BITS-1:0] write_at, read_at;
  logic [PTR_BITS:0] stored;         // how many are in "store", 0 to DEPTH

  // The oldest answer moves to an output register, so the big multiplexer that reads the
  // store has a whole clock cycle to itself.
  logic take;
  assign take = (stored != '0) && (!out_valid || out_ready);

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      write_at  <= '0;
      read_at   <= '0;
      stored    <= '0;
      out_valid <= 1'b0;
    end else begin
      if (write) write_at <= (write_at == LAST) ? '0 : write_at + 1'b1;
      if (take) read_at <= (read_at == LAST) ? '0 : read_at + 1'b1;
      if (write && !take) stored <= stored + 1'b1;
      if (take && !write) stored <= stored - 1'b1;
      if (take) out_valid <= 1'b1;
      else if (out_ready) out_valid <= 1'b0;
    end
  end

  always_ff @(posedge clk) begin
    for (int n = 0; n < DEPTH; n++)
      if (write && write_at == PTR_BITS'(n)) store[n] <= write_data;
    if (take) out_data <= store[read_at];
  end
endmodule
