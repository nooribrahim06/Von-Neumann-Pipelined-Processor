# Run a program on the processor in ModelSim.
#
#   1. python assembler.py tests/sample.asm          (makes tests/sample.mem)
#   2. In ModelSim, from any folder (use forward slashes):
#      do E:/College/Projects/Architecture/Processor/run.do E:/path/to/program.mem
#      or, after "cd E:/College/Projects/Architecture/Processor":
#      do run.do tests/sample.mem                    (runs 2000 ns)
#      do run.do tests/sample.mem 5000               (runs 5000 ns)
#      do run.do tests/sample.mem 5000 dynamic       (2-bit dynamic branch prediction)
#   The script switches ModelSim to the Processor folder (work library goes there).
#
# After it stops: "run 1000ns" to continue. To feed the input port or raise an
# interrupt, before or between runs:
#   force /tb_processor/inp 32'h0000000A
#   force /tb_processor/intr 1 ; run 10ns ; force /tb_processor/intr 0
# Reset is released at 30 ns; the clock period is 10 ns (rising edges at 5, 15, ...).

if {$argc < 1} { echo "usage: do run.do <program.mem> \[ns\] \[dynamic\]" ; abort }
quietly set memfile [file normalize $1]
quietly set t 2000
if {$argc >= 2} { quietly set t $2 }
quietly set bp false
if {$argc >= 3 && $3 eq "dynamic"} { quietly set bp true }
if {![file exists $memfile]} { echo "run.do: cannot find $memfile" ; abort }
# work from the folder this script is in, wherever ModelSim was started
cd [file dirname [file normalize [status file]]]

vlib work
vcom -2008 -quiet cpu_pkg.vhd pipeline.vhd registers.vhd register_file.vhd Sign_Ext.vhd \
    EX1_ALU.vhd EX2_ALU.vhd CCR.vhd cu_normal.vhd FORWARDING_UNIT.vhd Hazard_Unit.vhd \
    mem.vhd pc_reg.vhd branch_predictor.vhd sp_reg.vhd memory_unit.vhd fetch_stage.vhd decode_stage.vhd \
    ex1_stage.vhd ex2_stage.vhd mem_stage.vhd wb_stage.vhd processor.vhd tb/tb_processor.vhd

vsim -quiet -gDYNAMIC_BP=$bp work.tb_processor
echo "DYNAMIC_BP = $bp"
mem load -format hex -infile $memfile /tb_processor/dut/mem_u/ram/mem

add wave -noupdate /tb_processor/clk /tb_processor/rst /tb_processor/intr
add wave -noupdate -radix hex /tb_processor/inp /tb_processor/outp
add wave -noupdate -radix hex -label PC /tb_processor/dut/fetch_pc
add wave -noupdate -radix hex -label SP /tb_processor/dut/sp
add wave -noupdate -label CCR(C,N,Z) /tb_processor/dut/ex1_u/ccr_u/CCR
add wave -noupdate -radix hex -label R -expand /tb_processor/dut/id_u/rf/regs
add wave -noupdate -label hazard_state /tb_processor/dut/hz_u/state_reg

run ${t}ns
wave zoom full
