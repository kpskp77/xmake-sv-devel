`timescale 1ns/1ps

module tb;
    initial begin
`ifdef SV_WAVEFORM
`ifdef SV_WAVEFORM_VCD
        $display("waveform_tb: vcd");
        $dumpfile("waveform_tb.vcd");
`elsif SV_WAVEFORM_FST
        $display("waveform_tb: fst");
        $dumpfile("waveform_tb.fst");
`elsif SV_WAVEFORM_FSDB
        $display("waveform_tb: fsdb");
        $fsdbDumpfile("waveform_tb.fsdb");
`else
        $display("waveform_tb: waveform");
`endif
`ifdef SV_WAVEFORM_FSDB
        $fsdbDumpvars(0, tb);
`else
        $dumpvars(0, tb);
`endif
`else
        $display("waveform_tb: none");
`endif
        #1;
        $finish;
    end
endmodule
