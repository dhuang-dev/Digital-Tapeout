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

#Part b cocotb testbench w/ coverage comments

