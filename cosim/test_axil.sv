// Run from the repository root:
// $ verilator --binary --timing -Wno-fatal -Wno-WIDTH -Wno-PINMISSING --top test_axil \
//     cosim/test_axil.sv src/top.v src/main/*.sv src/kit/*.sv && ./obj_dir/Vtest_axil
module test_axil;
    bit clk, resetn, aw, w, ar, br, rr;
    bit [31:0] addr, value;
    wire awr, wr, arr, bv, rv;
    wire [31:0] data;
    always #1 clk = !clk;

    top dut (
        .S_AXI_ACLK(clk), .AXIS_ACLK(clk), .S_AXI_ARESETN(resetn), .AXIS_ARESETN(resetn),
        .S_AXI_AWADDR(0), .S_AXI_AWVALID(aw), .S_AXI_AWREADY(awr),
        .S_AXI_WDATA(value), .S_AXI_WSTRB(4'hf), .S_AXI_WVALID(w), .S_AXI_WREADY(wr),
        .S_AXI_BREADY(br), .S_AXI_BVALID(bv),
        .S_AXI_ARADDR(addr), .S_AXI_ARVALID(ar), .S_AXI_ARREADY(arr),
        .S_AXI_RDATA(data), .S_AXI_RVALID(rv), .S_AXI_RREADY(rr),
        .M_AXIS_TREADY(1'b1), .S_AXIS_TVALID(1'b0), .S_AXIS_TLAST(1'b0),
        .S_AXIS_TDATA(0), .S_AXIS_TSTRB(0)
    );

    // order 0: simultaneous, 1: address first, 2: data first.
    task automatic check(input int order, input int new_value);
        value = new_value;
        addr = 4;
        ar = 1;
        aw = order != 2;
        w = order != 1;
        if (!arr || !awr || !wr) $fatal(1, "not idle");
        @(negedge clk);
        ar = 0;
        addr = 0;
        aw = order == 2;
        w = order == 1;
        if ((aw && !awr) || (w && !wr)) $fatal(1, "second write channel stalled");
        @(negedge clk);
        aw = 0;
        w = 0;
        if (!rv || !bv) $fatal(1, "lost a response");
        // Accept the write response first. The read must remain pending.
        br = 1;
        @(negedge clk);
        br = 0;
        if (bv || !rv || arr) $fatal(1, "response changed under backpressure");
        rr = 1;
        @(negedge clk);
        if (bv || rv || !arr) $fatal(1, "duplicate response");
        ar = 1;
        @(negedge clk);
        ar = 0;
        @(negedge clk);
        if (!rv || data != new_value) $fatal(1, "write readback failed");
        @(negedge clk);
        rr = 0;
    endtask

    initial begin
        repeat (2) @(negedge clk);
        resetn = 1;
        @(negedge clk);
        check(0, 8);
        check(1, 0);
        check(2, 8);
        $display("PASS: simultaneous reads and writes with response stalls");
        $finish;
    end
endmodule
