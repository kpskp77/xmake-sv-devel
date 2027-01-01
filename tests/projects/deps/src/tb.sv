`timescale 1ns/1ps

module tb;
    import lib_pkg::*;

    initial begin
        if (LIB_VALUE != 5) begin
            $display("deps_tb: FAIL value=%0d", LIB_VALUE);
        end else begin
            $display("deps_tb: value=%0d", LIB_VALUE);
            $display("deps_tb: done");
        end
        $finish;
    end
endmodule
