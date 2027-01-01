`timescale 1ns/1ps

module tb;
    import mid_pkg::*;

    initial begin
        if (MID_VALUE != 9) begin
            $display("deps_tb: FAIL value=%0d", MID_VALUE);
        end else begin
            $display("deps_tb: value=%0d", MID_VALUE);
            $display("deps_tb: done");
        end
        $finish;
    end
endmodule
