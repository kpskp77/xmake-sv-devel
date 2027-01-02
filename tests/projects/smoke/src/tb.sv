`timescale 1ns/1ps
`include "counter_pkg.svh"

module tb;
    localparam int WIDTH = `COUNTER_WIDTH;

    logic clk = 1'b0;
    logic rst = 1'b1;
    logic en  = 1'b0;
    logic [WIDTH-1:0] count;

    counter #(
        .WIDTH(WIDTH)
    ) dut (
        .clk(clk),
        .rst(rst),
        .en(en),
        .count(count)
    );

    always #5 clk = ~clk;

    initial begin
        integer probe;
        probe = $fopen("workdir_probe.txt", "w");
        $fwrite(probe, "counter_tb: probe\\n");
        $fclose(probe);
        repeat (2) @(posedge clk);
        rst = 1'b0;
        en  = 1'b1;
        repeat (5) @(posedge clk);
        if (count < 3) begin
            $display("counter_tb: FAIL count=%0d", count);
        end else begin
            $display("counter_tb: count=%0d width=%0d", count, WIDTH);
            $display("counter_tb: done");
        end
        if ($test$plusargs("EXTRA")) begin
            $display("counter_tb: extra");
        end
        $finish;
    end
endmodule
