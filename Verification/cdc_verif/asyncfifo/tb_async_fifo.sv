`timescale 1ns/1ps

module tb_async_fifo;
    localparam int DATA_WIDTH = 4;
    localparam int FIFO_DEPTH = 8;

    logic wr_clk = 0;
    logic rd_clk = 0;
    logic rst_n = 0;

    logic wr_en = 0;
    logic [DATA_WIDTH-1:0] wr_data = '0;
    logic full;

    logic rd_en = 0;
    logic [DATA_WIDTH-1:0] rd_data;
    logic empty;

    async_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .FIFO_DEPTH(FIFO_DEPTH)
    ) dut (
        .wr_clk(wr_clk),
        .rd_clk(rd_clk),
        .rst_n(rst_n),
        .wr_en(wr_en),
        .wr_data(wr_data),
        .full(full),
        .rd_en(rd_en),
        .rd_data(rd_data),
        .empty(empty)
    );

    always #5 wr_clk = ~wr_clk;
    always #8.5 rd_clk = ~rd_clk;
    //diff clock periods to simulate diff timings

    logic [DATA_WIDTH-1:0] ref_q [$];
    logic [DATA_WIDTH-1:0] exp_rd_data = '0;
    logic check_rd = 0;

    always @(posedge wr_clk or negedge rst_n) begin
        if (!rst_n) 
            ref_q.delete();
            //empties everything
        else if (wr_en && !full)
            if (ref_q.size() >= FIFO_DEPTH)
                $error("Time: %0t, wrote when full",
                $time);
            else 
                ref_q.push_back(wr_data);
                //adds data to back of queue
    end

    always @(posedge rd_clk or negedge rst_n) begin
        if (!rst_n) begin
            exp_rd_data <= '0;
            check_rd <= 1'b0;
        end
        else if (rd_en && !empty) begin
            if (ref_q.size () == 0) begin
                $error("Time: %0t, read when empty",
                $time);
            end
            else begin
                exp_rd_data <= ref_q.pop_front();
                check_rd <= 1'b1;
            end
        end else begin
            check_rd <= 1'b0;
        end
    end

    //check resets
    astart1: assert property (@(posedge wr_clk) (!rst_n) |-> !full)
        else $error("Time: %0t, full during reset needs empty", $time);
    astart2: assert property (@(posedge rd_clk) (!rst_n) |-> empty)
        else $error("Time: %0t, not empty during reset", $time);
    
    //check overflow and empty reads
    aoverflow: assert property (
        @(posedge wr_clk) disable iff (!rst_n)
        ($past(rst_n)) && $past(wr_en) && $past(full) |-> (dut.wr_ptr == $past(dut.wr_ptr))
    ) else $error("Time: %0t wr_ptr incremented when full", $time);
    aunderflow: assert property(
        @(posedge rd_clk) disable iff (!rst_n)
        ($past(rst_n) && $past(rd_en) && $past(empty)) |-> (dut.rd_ptr == $past(dut.rd_ptr))
    ) else $error("Time: %0t rd_ptr incremented when empty", $time);
    
    //check gray codes
    a_wr_gray: assert property(
        @(posedge wr_clk) disable iff (!rst_n)
        $onehot0(dut.wr_ptr_gray ^ $past(dut.wr_ptr_gray))
    ) else $error("Time: %0t, wr_gray changed more than 1 bit", $time);
    a_rd_gray: assert property(
        @(posedge rd_clk) disable iff (!rst_n)
        $onehot0(dut.rd_ptr_gray ^ $past(dut.rd_ptr_gray))
    ) else $error("Time: %0t, rd_gray changed more than 1 bit", $time);

    //check 2ff syncs
    a_wr_sync: assert property (
        @(posedge rd_clk) disable iff (!rst_n)
        ($past(rst_n, 1) && $past(rst_n, 2))
        //to avoid reading reset data and accidentally getting assertion wrong
        |-> (dut.wr_ptr_gray_synced == $past(dut.wr_ptr_gray, 2))
    ) else $error("Time: %0t, synchronizer data mismatch", $time);
    a_rd_sync: assert property (
        @(posedge wr_clk) disable iff (!rst_n)
        ($past(rst_n, 1) && $past(rst_n, 2))
        |-> (dut.rd_ptr_gray_synced == $past(dut.rd_ptr_gray, 2))
    ) else $error("Time: %0t, synchronizer data mismatch", $time);

    //check final output data
    adata: assert property (
        @(posedge rd_clk) disable iff (!rst_n)
        check_rd |-> (rd_data == exp_rd_data)
    ) else $error("Time: %0t, rd_data (%0h) not equal to expected (%0h)",
            $time, rd_data, exp_rd_data);

initial begin
    $dumpfile("async_fifo.vcd");
    $dumpvars(0, tb_async_fifo);

        rst_n = 0;
        #40;
        rst_n = 1;
        repeat(4) @(negedge rd_clk);

        //test overflow to fill 10 into 8
        for (int i = 0; i < 10; i++) begin
            @(negedge wr_clk);
            wr_en = 1;
            wr_data = i[DATA_WIDTH-1:0] + 4'h1;
        end
        @(negedge wr_clk);
        //wait for posedge wr_clk to sample, then drop
        wr_en = 0;

        //test underflow to drain all 8 and try more
        repeat (4) @(negedge rd_clk);
        for (int i = 0; i < 10; i++) begin
            @(negedge rd_clk);
            rd_en = 1;
        end
        @(negedge rd_clk);
        //wait for posedge rd_clk to sample, then drop
        rd_en = 0;

    fork
        begin
            for (int i = 0; i < 60; i++) begin
                @(negedge wr_clk);
                wr_en = $urandom_range(0, 1);
                wr_data = $urandom_range(0, (1 << DATA_WIDTH) - 1);
            end
            @(negedge wr_clk);
            wr_en = 0;
        end
        begin
            for (int i = 0; i < 45; i++) begin
                //rd has longer cycle, so do need less
                @(negedge rd_clk);
                rd_en = $urandom_range(0, 1);
            end
            @(negedge rd_clk);
            rd_en = 0;
        end
    join

    //drain everything out, see if everything is drained
    repeat (4) @(negedge rd_clk);
    while (!empty) begin
        @(negedge rd_clk);
        rd_en = 1;
    end
    @(negedge rd_clk);
    rd_en = 0;

    repeat (4) @(negedge rd_clk);
    if (ref_q.size() != 0) begin
        $error("FIFO leaves in items after draining");
    end
    $finish;
end
endmodule