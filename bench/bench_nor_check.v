`timescale 1ns/1ps

module bench_nor_check;
    reg clk = 0;
    reg reset = 1;
    reg cut_power = 0;
    reg [31:0] cut_pattern = 0;
    reg fail_read = 0;
    reg cmd_valid = 0;
    wire cmd_ready;
    reg [1:0] cmd;
    reg [9:0] addr;
    reg [5:0] byte_count;
    reg [255:0] program_data;
    wire read_valid, done, ok;
    wire [7:0] read_data;
    integer cycle = 0;
    integer sent_at;
    integer testcase;
    integer i;

    bench_nor chip(clk, reset, cut_power, cut_pattern, fail_read, cmd_valid, cmd_ready,
                   cmd, addr, byte_count, program_data, read_valid, read_data, done, ok);
    always #5 clk = !clk;
    always @(posedge clk) cycle = cycle + 1;

    task issue;
        input [1:0] code;
        input [9:0] location;
        input [5:0] length;
        input [7:0] pattern;
        begin
            @(negedge clk);
            if (!cmd_ready) $finish_and_return(2);
            cmd = code;
            addr = location;
            byte_count = length;
            program_data = {32{pattern}};
            cmd_valid = 1;
            @(posedge clk);
            #1 sent_at = cycle;
            @(negedge clk);
            cmd_valid = 0;
        end
    endtask

    task expect_done;
        input integer delay;
        input expected_ok;
        begin
            wait(done);
            #1;
            if (cycle-sent_at != delay || ok !== expected_ok) $finish_and_return(3);
        end
    endtask

    task lose_power;
        input [31:0] pattern;
        begin
            repeat (5) @(negedge clk);
            cut_pattern = pattern;
            cut_power = 1;
            @(negedge clk);
            cut_power = 0;
            reset = 1;
            @(negedge clk);
            reset = 0;
        end
    endtask

    task expect_byte;
        input [9:0] location;
        input [7:0] expected;
        begin
            issue(0, location, 1, 0);
            expect_done(4, 1);
            if (!read_valid || read_data !== expected) $finish_and_return(4);
        end
    endtask

    initial begin
        if (!$value$plusargs("case=%d", testcase)) $finish_and_return(1);
        $dumpfile("nor-lines.vcd");
        $dumpvars(1, bench_nor_check);
        repeat (2) @(negedge clk);
        reset = 0;
        if (testcase == 3 || testcase == 4) begin
            expect_byte(0, 8'h52);
            expect_byte(1, 8'h31);
            expect_byte(2, 8'hf7);
            expect_byte(3, 8'hff);
            expect_byte(6, 8'h09);
            expect_byte(248, 8'ha5);
            expect_byte(258, 8'h00);
            expect_byte(259, 8'h00);
            if (testcase == 3) begin
                expect_byte(504, 8'ha5);
                $display("case=3 media loaded legacy ranges=65527..65535,0..8");
            end else begin
                expect_byte(504, 8'hff);
                $display("case=4 media loaded legacy first header retained second seal absent");
            end
            $finish;
        end
        if (testcase == 5 || testcase == 6) begin
            expect_byte(512, 8'h4d);
            expect_byte(513, 8'h31);
            expect_byte(516, 8'h09);
            expect_byte(46, 8'h47);
            expect_byte(566, testcase == 5 ? 8'h47 : 8'h46);
            expect_byte(689, testcase == 5 ? 8'h5a : 8'hff);
            $display("case=%0d original=47 duplicate=%02x last_slot_seal=%02x",
                     testcase, testcase == 5 ? 8'h47 : 8'h46,
                     testcase == 5 ? 8'h5a : 8'hff);
            $finish;
        end
        issue(1, 0, 16, 8'h5a);
        expect_done(24, 1);
        issue(1, 256, 4, 8'h00);
        expect_done(24, 1);
        if (testcase == 1) begin
            issue(1, 16, 16, 8'h00);
            lose_power(32'h0000ff0f);
            expect_byte(0, 8'h5a);
            expect_byte(15, 8'h5a);
            expect_byte(16, 8'hf0);
            expect_byte(17, 8'h00);
            expect_byte(18, 8'hff);
            expect_byte(256, 8'h00);
            fail_read = 1;
            issue(0, 0, 12, 0);
            expect_done(4, 0);
            if (read_valid) $finish_and_return(5);
            $display("case=1 program-cut sibling=5a torn=f0,00,ff read_error=explicit");
        end else if (testcase == 2) begin
            issue(2, 0, 0, 0);
            lose_power(32'h000000a0);
            expect_byte(0, 8'hfa);
            expect_byte(1, 8'h5a);
            expect_byte(256, 8'h00);
            issue(2, 0, 0, 0);
            expect_done(144, 1);
            expect_byte(0, 8'hff);
            expect_byte(256, 8'h00);
            $display("case=2 erase-cut partial=fa,5a unchanged_sector=00 complete=144");
        end else begin
            $finish_and_return(6);
        end
        $finish;
    end

    initial begin
        #100000;
        $finish_and_return(7);
    end
endmodule
