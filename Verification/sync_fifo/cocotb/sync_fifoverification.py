#Part A
#The first fifo has waves/dump.vcd and the second has waves/dump.fst
#r_data [7:0] shows green for the first fifo, and read xx (red) for the second
#even when rst_n goes high at 1, both pointers still shown xxx
#SV evals x conditions differently in if-else vs ternary; both are cases of x propogation
#an if condition treats an x as false; since empty is x, it goes to the else branch
#this is x optimism (x treated as a 0 or 1 known value)
#with multiplexor logic, simulator treats r_ptr as xxx, x pessimism
#causes all outputs affected by input x (r_ptr) to have x too

#to fix:
#!rst_n clears the fifo memory array but w_ptr and r_ptr not reset
#they start as xxx when powered on, staying at xxx and then x propogation happens
#set w_ptr and r_ptr to 0 inside !rst_n block
# w_ptr <= 'b0;
# r_ptr <= 'b0;
#then do the for loop for fifo

#Part B cocotb testbench w/ coverage comments

from collections import deque
import random
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, ReadOnly, Timer

async def sync_fifo(dut, clk_period_ns=10, reset_cycles=3) :

    cocotb.start_soon(Clock(dut.clk, clk_period_ns, units="ns").start())
    #dut clk every 5 ns, 10 ns period

    dut.rst_n.value = 0
    dut.in_valid.value = 0
    dut.w_data.value = 0
    dut.out_ready.value = 0
    #default values, active reset

    for _ in range(reset_cycles):
        await RisingEdge(dut.clk)
    #wait 3 rising edge cycles for clean reset

    await Timer(1, units="ns")
    #wait 1 ns after rising clock edge to transition clean
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

class FifoScoreboard:
    def __init__(self, depth: int):
        self.depth = depth
        self.expected = deque()
    #setting depth and write/read functions

    def pre_edge_check(self, dut):
        #checking combinational oututs
        is_empty = len(self.expected) == 0
        is_full = len(self.expected) == self.depth


        exp_in_ready = 0 if is_full else 1
        exp_out_valid = 0 if is_empty else 1

        assert int(dut.in_ready.value) == exp_in_ready, (
            f"got {dut.in_ready.value}, expected {exp_in_ready}"
        )
        assert int(dut.out_valid.value) == exp_out_valid, (
            f"got {dut.out_valid.value}, expected {exp_out_valid}"
        )

        #making sure r_data is right value to give out, don't need for write
        #because written data is put into slot directly
        if exp_out_valid == 1:
            exp_data = self.expected[0]
            got_data = int(dut.r_data.value)
            assert got_data == exp_data, (
                f"got {got_data}, expected {exp_data}"
            )
    def update_edge(self, dut):
        in_true = int(dut.in_valid.value) == 1 and int(dut.in_ready.value) == 1
        out_true = int(dut.out_valid.value) == 1 and int(dut.out_ready.value) == 1

        if in_true:
            assert len(self.expected) < self.depth, "Scoreboard: FIFO overflow"
            self.expected.append(int(dut.w_data.value))
        if out_true:
            assert len(self.expected) > 0, "Scoreboard: nothing to read, empty"
            assert int(dut.r_data.value) == self.expected.popleft(), "Scoreboard: read data mismatch"

@cocotb.test()
async def sync_fifo_test(dut):
    depth = int(dut.FIFO_DEPTH.value)
    data_w = int(dut.DATA_W.value)
    max_val = (1<<data_w) - 1
    #biggest value for data width

    await sync_fifo(dut)
    sb = FifoScoreboard(depth=depth)
    rng = random.Random(42)

    #fill FIFO with data, check out_valid after 1st write, r_data
    for i in range (depth):
        sb.check_pre_edge(dut)

        dut.in_valid.value = 1
        dut.w_data.value = (0x10 + i) & max_val
        #set w_data to distinct values for each value so r_ptr
        #knows what to read properly
        dut.out_ready.value = 0

        await RisingEdge(dut.clk)
        sb.update_on_edge(dut)
        await Timer(1, units="ns")

    #trying overflow to check full, rewrites first slot if full fails
    sb.check_pre_edge(dut)
    dut.in_valid.value = 1
    dut.w_data.value = 0xFF & max_val
    dut.out_ready.value = 0

    await RisingEdge (dut.clk)
    sb.update_on_edge(dut)
    await Timer(1, unit="ns")
    #for both filling and overflowing, we wait 1 ns after
    #for all nbas to settle w/out race condition

    #drain to empty, checks in_ready valid after 1st read, and out_valid after empty
    for _ in range (depth):
        sb.check_pre_edge(dut)

        dut.in_valid.value = 0
        dut.out_ready.value = 1

        await RisingEdge(dut.clk)
        sb.update_on_edge(dut)
        await Timer(1, units="ns")

    #checks for empty works and stops, if fails r_ptr spits out garbage
    sb.check_pre_edge(dut)
    dut.in_valid.value = 0
    dut.out_ready.value = 1

    await RisingEdge(dut.clk)
    sb.update_on_edge(dut)
    await Timer(1, units="ns")

    #randomized test
    cov = {
        "empty": False,
        "full": False,
        "simul_rw": False,
        "write_only": False,
        "read_only": False,
    }

    for _ in range(200):
        sb.check_pre_edge(dut)

        dut.in_valid.value = rng.randint(0, 1)
        dut.out_ready.value = rng.randint(0, 1)
        dut.w_data.value = rng.randint(0, max_val)

        await RisingEdge(dut.clk)

        in_true = int(dut.in_valid.value) == 1 and int(dut.in_ready.value) == 1
        out_true = int(dut.out_valid.value) == 1 and int(dut.out_ready.value) == 1

        if len(sb.expected) == 0:
            cov["empty"] = True
        if len(sb.expected) == depth:
            cov["full"] = True
        if in_true and out_true:
            cov["simul_rw"] = True
        if in_true and not out_true :
            cov["write_only"] = True
        if out_true and not in_true:
            cov["read_only"] = True

        sb.update_on_edge(dut)
        await Timer(1, units = "ns")

    for event, seen in cov.items():
        assert seen, f"Coverage: {event} not seen"
#Coverage commentary
#Testbench covers rst_n w/ pointer and flag inital values, no x values leaked
#drives fifos to full and empty and tries to overwrite/read when empty
#checks data for correct data popped, and also fwft
#runs randomized 200 cycles, checking for coverage list of empty, full, write, read, and both

#Coverage holes:
#doesn't do mid operation resets with the FIFO is half full/full
#doesn't assert read data to be 0 with expected data 0 in the pre edge check for empty data

#Part C: FIFO cases
#The FIFO depth has to be power of 2, or else wrap bit does not work
#Additionally, the reset itself does not work properly, starting at xxx and causing x propogration
#Seeable when GTKWave shows r_data as xxx and the outputs propogate to x (in_ready, out_valid, empty, full)

#To make more efficient, delete the for loop in the reset block, and just use
#w_ptr <= '0 and r_ptr <= '0 for full reset and setting empty to 1 and out_valid to 1
#Quick and efficient resettable flip flop files




