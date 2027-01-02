`timescale 1ns/1ps

module tb;
    import native_mix_pkg::*;
    import "DPI-C" function int dpi_native_add(input int a, input int b);

    initial begin
        if (NATIVE_MIX_VALUE != 12) $fatal(1, "unexpected sv value %0d", NATIVE_MIX_VALUE);
        if (dpi_native_add(20, 22) != 42) $fatal(1, "unexpected dpi result");
        $display("mixed_native_tb: value=%0d done", NATIVE_MIX_VALUE);
        $finish;
    end
endmodule
