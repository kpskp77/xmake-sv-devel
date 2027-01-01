module tb;
    import "DPI-C" function int dpi_local_mul(input int a, input int b);
    import "DPI-C" function int dpi_local_add(input int a, input int b);
    import "DPI-C" function int dpi_pkg_add(input int a, input int b);
    import "DPI-C" function int dpi_ext_sub(input int a, input int b);

    initial begin
        int result;
        result = dpi_local_mul(3, 4) + dpi_local_add(1, 2) + dpi_pkg_add(5, 6) + dpi_ext_sub(10, 4);
        if (result != 32) begin
            $display("dpi_tb: FAIL result=%0d", result);
        end else begin
            $display("dpi_tb: result=%0d", result);
            $display("dpi_tb: done");
        end
        $finish;
    end
endmodule
