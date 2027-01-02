`timescale 1ns/1ps
`include "mix_pkg.svh"

package native_mix_pkg;
    localparam int NATIVE_MIX_VALUE = `NATIVE_MIX_SV_DEFINE + `NATIVE_MIX_HEADER_VALUE;
endpackage
