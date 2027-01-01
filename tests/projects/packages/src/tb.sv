`timescale 1ns/1ps
`include "multi_base_pkg.svh"
`include "multi_wrapper_pkg.svh"
`include "multi_top_pkg.svh"

module tb;
    import multi_base_pkg::*;
    import multi_wrapper_pkg::*;
    import multi_top_pkg::*;

    localparam int EXPECTED =
        `MULTI_BASE_HEADER_VALUE + `MULTI_BASE_DEFINE
        + `MULTI_WRAPPER_HEADER_VALUE + `MULTI_WRAPPER_DEFINE
        + `MULTI_TOP_HEADER_VALUE + `MULTI_TOP_DEFINE;

    initial begin
        if (TOP_VALUE != EXPECTED || WRAPPER_VALUE != 14 || BASE_VALUE != `MULTI_BASE_HEADER_VALUE) begin
            $display("packages_tb: FAIL value=%0d expected=%0d", TOP_VALUE, EXPECTED);
        end else begin
            $display("packages_tb: value=%0d", TOP_VALUE);
            $display("packages_tb: done");
        end
        $finish;
    end
endmodule
