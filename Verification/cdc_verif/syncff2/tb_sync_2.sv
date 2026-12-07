`timescale 1ns/1ps

module tb_sync_2;
    localparam int DATA_WIDTH = 4;

    logic clk = 0;
    logic rst_n = 0;
    logic [DATA_WIDTH-1:0] data_in = '0;
    logic [DATA_WIDTH-1:0] data_out;

    sync_2 #(
        .DATA_WIDTH(DATA_WIDTH)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(data_in),
        .data_out(data_out)
    );

    always #5 clk = ~clk;

    property p_reset;
        @(posedge clk) (!rst_n) |-> (data_out == '0);
    endproperty

    areset: assert property (p_reset)
        else $error("Time: %0t, data_out = %04b, not 0 during reset",
        $time, data_out);

    property p_2_cycles;
        @(posedge clk) disable iff (!rst_n)
        ($past(data_in, 2) != $past(data_in, 3)) |-> (data_out == $past(data_in, 2));
    endproperty
    //ask if data changed 2 cycles ago
    a_2_cycles: assert property (p_2_cycles)
        else $error("Time: %0t, data_out = %04b, not %04b after 2 cycles",
        $time, data_out, $past(data_in, 2));

    //now check for 1 bit changing (graycodes)
    property p_gray_in;
        @(posedge clk) disable iff (!rst_n)
        $onehot0(data_in ^ $past(data_in));
    endproperty

    a_gray_input: assert property (p_gray_in)
        else $error("Time: %0t, multiple bits changed on data_in from %04b -> %04b",
        $time, $past(data_in), data_in);

    initial begin
        $dumpfile("sync_2.vcd");
        $dumpvars(0, tb_sync_2);

        rst_n = 0;
        data_in = 4'b0;
        repeat (2) @(negedge clk);
        rst_n = 1;
        //check reset thru 2 clocks

        @(negedge clk); data_in = 4'b1;
        repeat (3) @(negedge clk);
        //check 3 cycles thru everything, extra pulse for stability

        @(negedge clk); data_in = 4'b0011;
        repeat (3) @(negedge clk);

        @(negedge clk); data_in = 4'b0010;
        repeat (3) @(negedge clk);

        @(negedge clk); data_in = 4'b0110;
        repeat (3) @(negedge clk);

        $finish;
    end
endmodule

//all 3 SVAs passed with 0 errors
//sync2 is a valid 2ff synchronizer, only with single bit transitions (graycodes)
//data_in has to be stable so pulses are not missed.