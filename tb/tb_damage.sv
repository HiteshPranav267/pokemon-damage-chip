// Self-checking testbench for both versions. Compile with +define+FAST for the fast one.
//
// It reads inputs and expected answers written by the Rust model (bin "vectors"), feeds
// them in with random gaps, takes answers with random stalls, and checks that every
// answer is right, in order, and that nothing is lost.
//
// Plusargs: +vectors=<file> +seed=<n> +stall=<percent of cycles> +trace=<n inputs>
`ifdef FAST
`define DUT damage_fast
`define DUT_NAME "damage_fast"
`else
`define DUT damage_small
`define DUT_NAME "damage_small"
`endif

module tb_damage;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  // Same order as the vector file. 49 bits.
  typedef struct packed {
    logic [6:0] level;
    logic [7:0] power;
    logic [9:0] attack;
    logic [9:0] defence;
    logic       critical;
    logic       same_type;
    logic [1:0] effect1;
    logic [1:0] effect2;
    logic [7:0] random;
  } request_t;

  typedef struct packed {
    logic        miss;
    logic [12:0] damage;
  } answer_t;

  logic in_valid = 0, in_ready, out_valid, out_ready = 0;
  request_t req;
  answer_t got;

  `DUT dut (
      .clk, .rst_n, .in_valid, .in_ready,
      .level(req.level), .power(req.power), .attack(req.attack), .defence(req.defence),
      .critical(req.critical), .same_type(req.same_type),
      .effect1(req.effect1), .effect2(req.effect2), .random(req.random),
      .out_valid, .out_ready, .damage(got.damage), .miss(got.miss)
  );

  // Expected answers and accept times, oldest first. Plain bits, because Icarus Verilog has
  // no queues of structs.
  logic [13:0] expected[$];
  longint  accepted_at[$];
  logic [48:0] accepted_req[$];

  string file_name;
  int file, seed, seed_state, stall, trace_left;
  int sent = 0, checked = 0, errors = 0;
  longint cycle = 0, first_out = 0, last_out = 0, min_latency = 1 << 30, max_latency = 0;
  longint in_stalls = 0, out_stalls = 0;
  answer_t next_answer;
  bit file_done = 0;
  int long_stall = 0;

  function automatic bit go();     // true unless we should stall this cycle
    return ($urandom_range(99) >= stall);
  endfunction

  initial begin
    if (!$value$plusargs("vectors=%s", file_name)) $fatal(1, "need +vectors=<file>");
    if (!$value$plusargs("seed=%d", seed)) seed = 1;
    if (!$value$plusargs("stall=%d", stall)) stall = 0;
    if (!$value$plusargs("trace=%d", trace_left)) trace_left = 0;
    file = $fopen(file_name, "r");
    if (file == 0) $fatal(1, "cannot open %s", file_name);
    seed_state = seed;               // $urandom may change its argument
    void'($urandom(seed_state));
    repeat (4) @(posedge clk);
    rst_n <= 1;
  end

  always @(posedge clk) if (rst_n) begin
    cycle <= cycle + 1;

    // ---- Input side
    if (in_valid && in_ready) begin
      expected.push_back(next_answer);
      accepted_at.push_back(cycle);
      accepted_req.push_back(req);
      sent <= sent + 1;
    end
    if (in_valid && !in_ready) in_stalls <= in_stalls + 1;
    // Once valid is high, it stays high and the data stays put until ready.
    if (!in_valid || in_ready) begin
      automatic request_t r;
      automatic answer_t a;
      in_valid <= 0;
      if (!file_done && go()) begin
        if ($fscanf(file, "%h %h", r, a) == 2) begin
          req <= r;
          next_answer <= a;
          in_valid <= 1;
        end else file_done <= 1;
      end
    end

    // ---- Output side
    // With stalls on, sometimes stop taking answers for 100 cycles. Short random stalls would
    // never fill the waiting room of the fast version.
    if (long_stall > 0) long_stall <= long_stall - 1;
    else if (stall > 0 && $urandom_range(999) == 0) long_stall <= 100;
    out_ready <= go() && long_stall == 0;
    if (out_valid && !out_ready) out_stalls <= out_stalls + 1;
    if (out_valid && out_ready) begin
      if (expected.size() == 0) begin
        errors <= errors + 1;
        $display("ERROR: an answer came out that nobody asked for");
      end else begin
        automatic answer_t want = expected.pop_front();
        automatic longint latency = cycle - accepted_at.pop_front();
        automatic request_t from = accepted_req.pop_front();
        if (got !== want) begin
          errors <= errors + 1;
          if (errors < 5) $display("ERROR: input %h gave %h, expected %h", from, got, want);
        end
        if (latency < min_latency) min_latency <= latency;
        if (latency > max_latency) max_latency <= latency;
        if (checked == 0) first_out <= cycle;
        last_out <= cycle;
        checked <= checked + 1;
      end
    end

    // "checked" shows its new value one cycle after the last answer. If an answer is
    // lost, checked never reaches sent, and the timeout below ends the run as a failure.
    if (file_done && !in_valid && checked == sent) finish_up();
  end

  // The answer must not change or disappear while it waits to be taken.
  logic was_waiting = 0;
  answer_t held;
  always @(posedge clk) begin
    if (rst_n && was_waiting && (!out_valid || got !== held)) begin
      errors <= errors + 1;
      $display("ERROR: the answer changed while it was waiting");
    end
    was_waiting <= rst_n && out_valid && !out_ready;
    held <= got;
  end

  // Give up if nothing comes out for a long time.
  longint quiet = 0;
  always @(posedge clk) begin
    quiet <= (out_valid && out_ready) ? 0 : quiet + 1;
    if (quiet > 20000) $fatal(1, "nothing came out for 20000 cycles");
  end

`ifndef FAST
`ifndef GATES
  // Print the registers in the format of the Rust bin "machine_trace".
  always @(negedge clk) if (rst_n && trace_left > 0 && dut.state != dut.IDLE) begin
    $display("T %0d %0d %0d %0d %0d %0d %0d", dut.state, dut.step, dut.count,
             dut.x, dut.prod, dut.rem, dut.op);
    if (dut.state == dut.DONE && out_ready) trace_left = trace_left - 1;
  end
`endif
`endif

  task automatic finish_up();
    $display("%s: sent %0d, checked %0d, errors %0d", `DUT_NAME, sent, checked, errors);
    $display("seed %0d, stall %0d%%, waiting cycles: input %0d, output %0d",
             seed, stall, in_stalls, out_stalls);
    $display("latency %0d to %0d cycles, average spacing %.3f cycles", min_latency, max_latency,
             real'(last_out - first_out) / real'(checked - 1));
    if (errors == 0 && checked == sent && checked > 0) $display("PASS");
    else $fatal(1, "FAIL");
    $finish;
  endtask
endmodule
