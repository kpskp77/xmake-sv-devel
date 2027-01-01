`timescale 1ns/1ps
`include "mix_dep.svh"

package mix_dep_pkg;
    localparam int DEP_VALUE = `MIX_DEP_HEADER + `MIX_DEP_DEFINE;
endpackage
