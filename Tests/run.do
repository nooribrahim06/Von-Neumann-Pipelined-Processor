# Run a program on the processor in ModelSim.
#
#   1. From the repository root:   python assembler.py Tests/OneOperand.asm -o OneOperand
#                                  (makes OneOperand.mem)
#   2. In ModelSim (use forward slashes):
#      do <repo>/Tests/run.do <program.mem>                 runs 2000 ns, static prediction
#      do <repo>/Tests/run.do <program.mem> 5000            runs 5000 ns
#      do <repo>/Tests/run.do <program.mem> 5000 dynamic    2-bit dynamic branch prediction
#   e.g. after "cd <repo>":  do Tests/run.do OneOperand.mem
#   A relative <program.mem> path is taken from the folder ModelSim is in when you
#   call the script. The script then switches ModelSim to the repository root
#   (the work library is created there).
#
# After it stops: "run 1000ns" to continue. To feed the input port or raise an
# interrupt, before or between runs:
#   force /tb_processor/inp 32'h0000000A
#   force /tb_processor/intr 1 ; run 10ns ; force /tb_processor/intr 0
# Reset is released at about 20 ns; the clock period is 10 ns.

if {$argc < 1} { echo "usage: do run.do <program.mem> \[ns\] \[dynamic\]" ; abort }
quietly set memfile [file normalize $1]
quietly set t 2000
if {$argc >= 2} { quietly set t $2 }
quietly set bp false
if {$argc >= 3 && $3 eq "dynamic"} { quietly set bp true }
if {![file exists $memfile]} { echo "run.do: cannot find $memfile" ; abort }

# work from the repository root (the folder above Tests/), wherever ModelSim was started
cd [file dirname [file dirname [file normalize [status file]]]]

vlib work
# compile order: packages, components, stages, top level, testbench
vcom -2008 -quiet \
    RTL/Packages/cpu_pkg.vhd \
    RTL/Packages/pipeline.vhd \
    RTL/Registers/registers.vhd \
    RTL/Registers/register_file.vhd \
    RTL/Registers/CCR.vhd \
    RTL/Registers/pc_reg.vhd \
    RTL/Registers/sp_reg.vhd \
    RTL/Components/ALU/Sign_Ext.vhd \
    RTL/Components/ALU/EX1_ALU.vhd \
    RTL/Components/ALU/EX2_ALU.vhd \
    {RTL/Components/Logic Units/Control_Unit.vhd} \
    {RTL/Components/Logic Units/Forwarding_Unit.vhd} \
    {RTL/Components/Logic Units/Hazard_Unit.vhd} \
    {RTL/Components/Logic Units/Branch_Prediction_Unit.vhd} \
    RTL/Memory/mem.vhd \
    RTL/Memory/memory_unit.vhd \
    RTL/Stages/fetch_stage.vhd \
    RTL/Stages/decode_stage.vhd \
    RTL/Stages/ex1_stage.vhd \
    RTL/Stages/ex2_stage.vhd \
    RTL/Stages/mem_stage.vhd \
    RTL/Stages/wb_stage.vhd \
    RTL/Processor/processor.vhd \
    tb/tb_processor.vhd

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
