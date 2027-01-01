`timescale 1ns/1ps
`include "mix_dep.svh"
`include "mix_direct.svh"

module tb;
    import base_pkg::*;
    import mix_direct_pkg::*;

    localparam int EXPECTED =
        `MIX_DEP_HEADER + `MIX_DEP_DEFINE + `BASE_MIX_DEFINE + `MIX_DIRECT_HEADER + `MIX_DIRECT_DEFINE;

    initial begin
        if (MIX_BASE_VALUE + DIRECT_VALUE != EXPECTED) begin
            $display("mixed_tb: FAIL value=%0d expected=%0d", MIX_BASE_VALUE + DIRECT_VALUE, EXPECTED);
        end else begin
            $display("mixed_tb: value=%0d", MIX_BASE_VALUE + DIRECT_VALUE);
            $display("mixed_tb: done");
        end
        $finish;
    end
endmodule
