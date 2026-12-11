`timescale 1ns/1ps

// 维护台上串行 NOR 控制端的行为模型。没有记录格式或回收策略。
module bench_nor (
    input clk,
    input reset,
    input cut_power,
    input [31:0] cut_pattern,
    input fail_read,
    input cmd_valid,
    output cmd_ready,
    input [1:0] cmd,
    input [9:0] addr,
    input [5:0] byte_count,
    input [255:0] program_data,
    output reg read_valid,
    output reg [7:0] read_data,
    output reg done,
    output reg ok
);
    localparam READ = 2'd0;
    localparam PROGRAM = 2'd1;
    localparam ERASE = 2'd2;

    reg [7:0] memory [0:1023];
    reg busy;
    reg [1:0] active_command;
    reg [9:0] active_addr;
    reg [5:0] active_length;
    reg [255:0] active_data;
    reg active_read_failure;
    integer count_down;
    integer cursor;
    integer index;
    reg [1023:0] input_media;
    integer offset;
    reg [7:0] cut_mask;

    assign cmd_ready = !busy && !reset && !cut_power;

    initial begin
        busy = 0;
        read_valid = 0;
        done = 0;
        ok = 0;
        read_data = 0;
        for (index = 0; index < 1024; index = index + 1)
            memory[index] = 8'hff;
        if ($value$plusargs("media=%s", input_media))
            $readmemh(input_media, memory);
    end

    always @(posedge clk) begin
        read_valid <= 0;
        done <= 0;
        ok <= 0;
        if (cut_power) begin
            if (busy && active_command == PROGRAM) begin
                for (offset = 0; offset < active_length; offset = offset + 1) begin
                    cut_mask = (cut_pattern >> (8 * (offset % 4)));
                    memory[active_addr + offset] <= memory[active_addr + offset]
                        & (active_data[offset*8 +: 8] | ~cut_mask);
                end
            end
            if (busy && active_command == ERASE) begin
                for (offset = 0; offset < 256; offset = offset + 1) begin
                    cut_mask = (cut_pattern >> (8 * (offset % 4)));
                    memory[active_addr + offset] <= memory[active_addr + offset] | cut_mask;
                end
            end
            busy <= 0;
        end else if (reset) begin
            busy <= 0;
        end else if (busy) begin
            if (count_down > 1) begin
                count_down <= count_down - 1;
            end else if (active_command == READ) begin
                if (active_read_failure) begin
                    busy <= 0;
                    done <= 1;
                end else begin
                    read_valid <= 1;
                    read_data <= memory[active_addr + cursor];
                    if (cursor + 1 == active_length) begin
                        busy <= 0;
                        done <= 1;
                        ok <= 1;
                    end else begin
                        cursor <= cursor + 1;
                    end
                end
            end else begin
                if (active_command == PROGRAM) begin
                    for (offset = 0; offset < active_length; offset = offset + 1)
                        memory[active_addr + offset] <= memory[active_addr + offset]
                            & active_data[offset*8 +: 8];
                end else begin
                    for (offset = 0; offset < 256; offset = offset + 1)
                        memory[active_addr + offset] <= 8'hff;
                end
                busy <= 0;
                done <= 1;
                ok <= 1;
            end
        end else if (cmd_valid) begin
            if ((cmd == READ || cmd == PROGRAM)
                && (byte_count == 0 || byte_count > 32 || {1'b0, addr} + byte_count > 1024)) begin
                done <= 1;
            end else if (cmd == PROGRAM && {1'b0, addr[4:0]} + byte_count > 32) begin
                done <= 1;
            end else if (cmd == ERASE && addr[7:0] != 0) begin
                done <= 1;
            end else if (cmd == 2'd3) begin
                done <= 1;
            end else begin
                busy <= 1;
                active_command <= cmd;
                active_addr <= addr;
                active_length <= byte_count;
                active_data <= program_data;
                active_read_failure <= fail_read;
                cursor <= 0;
                case (cmd)
                    READ: count_down <= 4;
                    PROGRAM: count_down <= 24;
                    ERASE: count_down <= 144;
                endcase
            end
        end
    end
endmodule
