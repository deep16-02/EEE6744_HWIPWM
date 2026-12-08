# ctrl.sdc - timing constraints for the controller-only builds
# A 100 MHz target on the controller clock; the Fmax report shows how fast it can actually run.
create_clock -name clk -period 10.000 [get_ports clk]
derive_clock_uncertainty
# Controller I/O is not constrained: Fmax compares register-to-register logic only.
