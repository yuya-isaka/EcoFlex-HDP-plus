// From the repository root:
// $ verilator --binary --timing -Wno-WIDTH --top test_stream cosim/test_stream.sv \
//     src/main/stream_ctrl.sv src/kit/agu.sv && ./obj_dir/Vtest_stream

module stream_case #(parameter WORDS = 32) (input logic clk, output bit passed);
    localparam IW = WORDS == 1 ? 1 : $clog2(WORDS);
    logic rst = 1, last = 0, cont = 0, dst_ready = 0;
    wire dst_valid, dst_last, done, stream_v;
    wire [IW-1:0] stream_i;
    logic [IW-1:0] data;

    stream_ctrl #(.WI(WORDS-1)) dut (.*);

    // Mirror the registered data path in buffer_ctrl, using word indices as data.
    always_ff @(posedge clk)
        if (stream_v) data <= stream_i;

    task automatic send(input bit more, input bit stall);
        cont = more;
        dst_ready = !stall;
        last = 1;
        @(negedge clk);
        last = 0;

        // A receiver can wait for VALID before asserting READY.
        repeat (12) begin
            if (dst_valid) break;
            @(negedge clk);
        end
        if (!dst_valid) $fatal(1, "%0d words: timeout waiting for VALID", WORDS);

        for (int i = 0; i < WORDS; ++i) begin
            dst_ready = !stall;
            for (int n = stall ? 3 : 0; n >= 0; --n) begin
                if (!dst_valid || data != i || dst_last != (!more && i == WORDS-1) || done)
                    $fatal(1, "%0d words: invalid output at word %0d", WORDS, i);
                dst_ready = (n == 0);
                @(negedge clk);
            end
        end
        if (!done || dst_valid) $fatal(1, "expected completion on final handshake");
        @(negedge clk);
        if (done || dst_valid) $fatal(1, "extra completion or word");
    endtask

    initial begin
        repeat (2) @(negedge clk);
        rst = 0;
        send(1, 1);
        send(0, 1);
        send(0, 0);
        passed = 1;
    end
endmodule

module test_stream;
    bit clk;
    wire one, eight, thirty_two;
    always #1 clk = !clk;
    stream_case #(.WORDS(1)) a (clk, one);
    stream_case #(.WORDS(8)) b (clk, eight);
    stream_case #(.WORDS(32)) c (clk, thirty_two);
    initial begin
        wait (one && eight && thirty_two);
        $display("PASS: stream startup, backpressure, TLAST and done");
        $finish;
    end
endmodule
