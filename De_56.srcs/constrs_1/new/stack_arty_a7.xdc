# Arty A7-35T - System Clock 100 MHz
set_property -dict {PACKAGE_PIN E3 IOSTANDARD LVCMOS33} [get_ports {sys_clock}]

#create_clock -name sys_clk -period 10.000 [get_ports {sys_clock}]