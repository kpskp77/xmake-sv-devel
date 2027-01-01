`timescale 1ns/1ps
`include "multi_wrapper_pkg.svh"

package multi_wrapper_pkg;
    import multi_base_pkg::*;

    localparam int WRAPPER_VALUE =
        BASE_VALUE + `MULTI_BASE_DEFINE + `MULTI_WRAPPER_HEADER_VALUE + `MULTI_WRAPPER_DEFINE;
endpackage
