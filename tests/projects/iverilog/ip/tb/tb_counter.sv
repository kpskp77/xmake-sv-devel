// this ip testbench must never be compiled into a consumer target
module tb_counter;
    initial begin
        $display("ip testbench, should never be compiled");
        $finish;
    end
endmodule
