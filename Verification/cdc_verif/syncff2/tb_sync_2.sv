'timescale 1ns/1ps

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
        $time, data_out)

    property p_2_cycles;
        @(posedge clk) disable iff (!rst_n)
        ($past(data_in, 2) != $past(data_in, 3)) |-> (data_out == $past(data_in, 2));
    endproperty

    a_2_cycles: assert property (p_2_cycles)
        else $error("Time: &0t, data_out = %04b, not %04b after 2 cycles",
        $time, data_out, $past(data_in, 2));

    //now check for 1 bit changing (graycodees)

endmodule