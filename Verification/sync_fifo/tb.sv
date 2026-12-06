module tb;
    logic clk = 0, rst_n = 0;
    logic in_valid = 0, in_ready;
    logic [7:0] w_data = 0;
    logic out_valid, out_ready = 0;
    logic [7:0] r_data;

    sync_fifo #(.FIFO_DEPTH(3), .DATA_W(8)) dut (.*);

    always #5 clk = ~clk;

    integer i;
    initial begin
        $dumpfile("waves/bug.vcd");
        $dumpvars(0, tb);

        repeat (2) @(negedge clk);
        rst_n = 1;

        // Push 4 bytes into a depth-3 FIFO
        for (i = 0; i < 4; i = i + 1) begin
            in_valid = 1;
            w_data   = 8'h10 + i;
            @(negedge clk);
        end
        in_valid = 0;

        // Drain 4 bytes back out
        out_ready = 1;
        repeat (4) @(negedge clk);
        out_ready = 0;

        repeat (2) @(negedge clk);
        $finish;
    end
endmodule
