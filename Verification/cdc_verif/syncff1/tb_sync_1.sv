//SVA testbench

`timescale 1ns/1ps

module tb_sync_1;
    logic clk_a = 0;
    logic clk_b = 0;
    logic rst_n = 0;
    logic data_in = 0;
    logic data_out;

    sync_1 dut (
        .clk_a(clk_a),
        .clk_b(clk_b),
        .rst_n(rst_n),
        .data_in(data_in),
        .data_out(data_out)
    );

    always #15 clk_a = ~clk_a;
    always #5 clk_b = ~clk_b;
    //clk_a is 30ns full period (15ns flip), clk_b is 10ns/5ns respectively

    // Reset check: data_out must be 0 during reset
    property p_reset;
        @(posedge clk_b) (!rst_n) |-> (data_out == 1'b0);
    endproperty

    a_reset: assert property (p_reset)
        else $error("Time: %0t, data_out=%0b is not 0 during reset!", $time, data_out);

    //property of 2ff sync
    property p_2_cycles;
        @(posedge clk_b) disable iff (!rst_n)
        ($past(data_in, 2) != $past(data_in, 3)) |-> ($changed(data_out) && data_out == $past(data_in, 2));
        //based on clk_b, would use ##2 but verilator no support
    endproperty
    //

    a_2_cycles: assert property (p_2_cycles)
        else $error("Time: %0t, data_out = %0b, not %0b after 2 cycles", 
                    $time, data_out, $past(data_in, 2));

    initial begin
        $dumpfile("sync_1.vcd");
        $dumpvars(0, tb_sync_1);

        rst_n = 0;
        data_in = 0;
        #35;
        //waits thru 1 clk a cycle (30ns), and 3 clk b cycles (10ns)
        rst_n = 1;

        @(negedge clk_b);
        data_in = 1;
        repeat (6) @(negedge clk_b);
        //gives valid time for assertion of property

        @(negedge clk_b);
        data_in = 0;
        repeat (6) @(negedge clk_b);

        $finish;
    end
endmodule

//not passing waveform because of clock values, 1st ff on clk_a and 2nd ff on clk_b
//doesn't let full clk_b cycle to resolve metastability, only one ff w/ clk_b
//metastability issue, also fails timing

//Fails w/ CDCs because metastability can propogate out of data_out (1 clk_b cycle)
//Additionally, if ff1 with clk_a is slower (like 30ns vs 10ns), clk_b only gets data
//2 cycles after data_in changes