`timescale 1ns/1ps

module syn_fifo_tb;

    parameter DATA_WIDTH = 8;
    parameter DEPTH      = 8;

    logic                  clk, rst;
    logic                  w_en, r_en;
    logic [DATA_WIDTH-1:0] data_in;
    logic [DATA_WIDTH-1:0] data_out;
    logic                  full, empty;

    // Reference model — mirrors what the FIFO should contain
    logic [DATA_WIDTH-1:0] ref_q [$];
    int pass_count, fail_count;

    // DUT
    syn_fifo #(.DEPTH(DEPTH), .DATA_WIDTH(DATA_WIDTH)) dut (
        .clk(clk), .rst(rst),
        .w_en(w_en), .r_en(r_en),
        .data_in(data_in),
        .data_out(data_out),
        .full(full), .empty(empty)
    );

    // Single clock driver — no race with a second initial block
    initial clk = 1'b0;
    always  #5 clk = ~clk;

    // Waveform dump
    initial begin
        $dumpfile("dump.vcd");
        $dumpvars;
    end

    // ── Tasks ─────────────────────────────────────────────────────────────
    // Signals are driven at negedge (midway between posedges) so they are
    // stable well before the next posedge samples them.
    // Outputs are checked 1 ns after posedge, after NBA has settled.

    task automatic do_write(input logic [DATA_WIDTH-1:0] d);
        logic will_write;
        @(negedge clk);
        w_en     = 1'b1;
        data_in  = d;
        will_write = !full;          // sample before posedge commits the write
        if (will_write) ref_q.push_back(d);
        @(posedge clk); #1;          // write registers here
        w_en = 1'b0;
    endtask

    task automatic do_read();
        logic [DATA_WIDTH-1:0] exp;
        logic will_read;
        @(negedge clk);
        r_en      = 1'b1;
        will_read = !empty;          // sample before posedge commits the read
        @(posedge clk); #1;          // data_out updated by NBA
        if (will_read) begin
            exp = ref_q.pop_front();
            if (data_out === exp) begin
                $display("[PASS] t=%0t  data_out=0x%02h", $time, data_out);
                pass_count++;
            end else begin
                $error("[FAIL] t=%0t  got=0x%02h  expected=0x%02h", $time, data_out, exp);
                fail_count++;
            end
        end
        r_en = 1'b0;
    endtask

    task automatic apply_reset();
        @(negedge clk); rst = 1'b0;
        repeat(4) @(posedge clk);
        @(negedge clk); rst = 1'b1;
        ref_q.delete();
    endtask

    // ── Main test sequence ────────────────────────────────────────────────
    initial begin
        w_en = 0; r_en = 0; data_in = 0;
        pass_count = 0; fail_count = 0;

        // Reset
        rst = 1'b0;
        repeat(4) @(posedge clk);
        @(negedge clk); rst = 1'b1;
        repeat(2) @(posedge clk);

        // ── Test 1: Alternating write / read ─────────────────────────────
        $display("\n=== TEST 1: Alternating write/read ===");
        for (int i = 0; i < 10; i++) begin
            do_write($urandom_range(0, 255));
            do_read();
        end

        // ── Test 2: Fill to full capacity ────────────────────────────────
        $display("\n=== TEST 2: Fill to capacity (%0d items) ===", DEPTH);
        for (int i = 0; i < DEPTH; i++)
            do_write(8'hA0 + i[7:0]);
        #1;
        if (full) begin
            $display("[PASS] full asserted after %0d writes", DEPTH);
            pass_count++;
        end else begin
            $error("[FAIL] full not asserted after %0d writes — capacity bug", DEPTH);
            fail_count++;
        end

        // ── Test 3: Overflow (write to a full FIFO — must be blocked) ────
        $display("\n=== TEST 3: Overflow attempt ===");
        @(negedge clk); w_en=1; data_in=8'hFF;
        @(posedge clk); #1;
        if (full) begin
            $display("[PASS] overflow blocked — data rejected");
            pass_count++;
        end else begin
            $error("[FAIL] overflow not blocked");
            fail_count++;
        end
        w_en = 1'b0;

        // ── Test 4: Drain to empty ────────────────────────────────────────
        $display("\n=== TEST 4: Drain to empty ===");
        for (int i = 0; i < DEPTH; i++)
            do_read();
        #1;
        if (empty) begin
            $display("[PASS] empty asserted after draining");
            pass_count++;
        end else begin
            $error("[FAIL] empty not asserted after draining");
            fail_count++;
        end

        // ── Test 5: Underflow (read from empty FIFO — must be blocked) ───
        $display("\n=== TEST 5: Underflow attempt ===");
        @(negedge clk); r_en=1;
        @(posedge clk); #1;
        if (empty) begin
            $display("[PASS] underflow blocked — read suppressed");
            pass_count++;
        end else begin
            $error("[FAIL] underflow not blocked");
            fail_count++;
        end
        r_en = 1'b0;

        // ── Test 6: Simultaneous read and write ───────────────────────────
        $display("\n=== TEST 6: Simultaneous read + write ===");
        do_write(8'h55);            // pre-load one item
        @(negedge clk);
        w_en=1; r_en=1; data_in=8'hAA;
        if (!full)  ref_q.push_back(8'hAA);
        @(posedge clk); #1;
        // 0x55 should appear on data_out; 0xAA has entered the FIFO
        begin
            logic [7:0] exp;
            exp = ref_q.pop_front();   // pops 0x55
            if (data_out === exp) begin
                $display("[PASS] simultaneous R+W: read=0x%02h", data_out);
                pass_count++;
            end else begin
                $error("[FAIL] simultaneous R+W: got=0x%02h exp=0x%02h", data_out, exp);
                fail_count++;
            end
        end
        w_en=1'b0; r_en=1'b0;
        do_read();                  // drain 0xAA

        // ── Test 7: Back-to-back burst write then burst read ──────────────
        $display("\n=== TEST 7: Burst write then burst read ===");
        for (int i = 0; i < DEPTH; i++) begin
            @(negedge clk); w_en=1; data_in=8'hB0 + i[7:0];
            if (!full) ref_q.push_back(8'hB0 + i[7:0]);
            @(posedge clk); #1;
        end
        w_en = 1'b0;
        for (int i = 0; i < DEPTH; i++)
            do_read();

        // ── Test 8: Reset mid-operation ───────────────────────────────────
        $display("\n=== TEST 8: Reset mid-operation ===");
        do_write(8'hCC);
        do_write(8'hDD);
        apply_reset();
        repeat(2) @(posedge clk); #1;
        if (empty) begin
            $display("[PASS] FIFO empty after mid-op reset");
            pass_count++;
        end else begin
            $error("[FAIL] FIFO not empty after reset");
            fail_count++;
        end

        // ── Summary ───────────────────────────────────────────────────────
        $display("\n========================================");
        $display("  RESULT: %0d passed  |  %0d failed", pass_count, fail_count);
        $display("========================================\n");
        #20 $finish;
    end

endmodule
