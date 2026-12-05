`timescale 1ns/1ps

module tb;
    localparam int WIDTH = 8;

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
        $finish;
    end
endmodule
