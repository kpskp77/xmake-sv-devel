`timescale 1ns/1ps
`include "multi_top_pkg.svh"

package multi_top_pkg;
    import multi_wrapper_pkg::*;

    localparam int TOP_VALUE =
        WRAPPER_VALUE + `MULTI_TOP_HEADER_VALUE + `MULTI_TOP_DEFINE;
endpackage
