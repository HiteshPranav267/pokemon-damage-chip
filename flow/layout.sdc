# Timing rules for the layout steps only. The final check uses signoff.sdc, so
# this file can make the tools work harder but can never hide a violation.
source $::env(SCRIPTS_DIR)/base.sdc
# The normal rules say an input changes 2 ns after the clock edge. In the slow corner the edge
# itself needs 2.1 ns to get through the clock tree, so new data overtook the clock on 17 inputs.
# Here inputs may change after 1.6 ns, which makes hold repair add buffers to those paths.
set_input_delay -min 1.6 -clock $clocks $all_inputs_wo_clk_rst
