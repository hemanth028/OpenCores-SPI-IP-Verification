vlib work
#vlog list.svh
#vsim -novopt -suppress 12110 top
#add wave -position insertpoint sim:/top/pif/*
#add wave -position insertpoint sim:/top/dut/state
#add wave -position insertpoint sim:/top/dut/wfempty
#add wave -position insertpoint sim:/top/dut/wfwe
#add wave -position insertpoint sim:/top/dut/wfdout
#add wave -position insertpoint sim:/top/dut/rfdout
#add wave -position insertpoint sim:/top/dut/rfwe
#add wave -position insertpoint sim:/top/dut/rfempty
#add wave -position insertpoint sim:/top/dut/treg
#add wave -position insertpoint sim:/top/dut/bcnt
#add wave -position insertpoint sim:/top/dut/clkcnt
#do wave.do
#run -all

#vlib work
#vlog list.svh
#
## same coverage types as before, no module filter (safe syntax)
#vopt work.top +cover=bcestf -o write_read
#
#vsim -coverage -assertcover write_read
#add wave -position insertpoint sim:/top/pif/*
#
#onfinish stop          ;# $finish stops the sim instead of exiting, so we can save
#run -all
#coverage save optimize_2.ucdb
#

vlib work
vlog list.svh

vopt work.top +cover=bcestf -o write_read

vsim -coverage -assertcover write_read
add wave -position insertpoint sim:/top/pif/*

onfinish stop
run -all

# exclusions can be applied here, while the simulation is still loaded
do exclusion.do

coverage save exclusion_1.ucdb
vcover report -details -html -htmldir cov_html exclusion_1.ucdb
#vlib work
#vlog list.svh

#vsim -voptargs="+acc=a" -assertdebug -msgmode both -suppress 12110 top
#vsim -voptargs="+acc" -assertdebug -msgmode both -suppress 12110 top
#add wave -position insertpoint sim:/top/pif/*
#add wave -position insertpoint sim:/top/dut/state
#add wave -position insertpoint sim:/top/dut/wfempty
#add wave -position insertpoint sim:/top/dut/wfwe
#add wave -position insertpoint sim:/top/dut/wfdout
#add wave -position insertpoint sim:/top/dut/rfdout
#add wave -position insertpoint sim:/top/dut/rfwe
#add wave -position insertpoint sim:/top/dut/rfempty
#add wave -position insertpoint sim:/top/dut/treg
#add wave -position insertpoint sim:/top/dut/bcnt
#add wave -position insertpoint sim:/top/dut/clkcnt

#add wave -position insertpoint sim:/top/dut/clk_i
#add wave -position insertpoint sim:/top/dut/ack_o
#add wave -position insertpoint sim:/top/dut/sck_o
#add wave -position insertpoint sim:/top/dut/spcr
#add wave -position insertpoint sim:/top/dut/state
#add wave -position insertpoint sim:/top/dut/ena

#run -all
