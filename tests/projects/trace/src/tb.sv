`timescale 1ns/1ps

module tb;
    initial begin
`ifdef SV_TRACE
`ifdef SV_TRACE_VCD
        $display("trace_tb: vcd");
        $dumpfile("trace_tb.vcd");
`elsif SV_TRACE_FST
        $display("trace_tb: fst");
        $dumpfile("trace_tb.fst");
`elsif SV_TRACE_FSDB
        $display("trace_tb: fsdb");
        $fsdbDumpfile("trace_tb.fsdb");
`else
        $display("trace_tb: trace");
`endif
`ifdef SV_TRACE_FSDB
        $fsdbDumpvars(0, tb);
`else
        $dumpvars(0, tb);
`endif
`else
        $display("trace_tb: none");
`endif
        #1;
        $finish;
    end
endmodule
