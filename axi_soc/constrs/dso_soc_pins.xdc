set_property -dict { PACKAGE_PIN C6 IOSTANDARD LVCMOS33 } [get_ports { vauxp4 }];
set_property -dict { PACKAGE_PIN C5 IOSTANDARD LVCMOS33 } [get_ports { vauxn4 }];

set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
