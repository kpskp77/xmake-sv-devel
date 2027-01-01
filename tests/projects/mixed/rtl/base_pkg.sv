`timescale 1ns/1ps

package base_pkg;
    import mix_dep_pkg::*;

    localparam int MIX_BASE_VALUE = DEP_VALUE + `BASE_MIX_DEFINE;
endpackage
