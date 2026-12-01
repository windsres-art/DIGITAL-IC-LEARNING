`timescale 1ns/1ps
module tb_width_up_fifo #(parameter RATIO = 3);
    reg clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    reg in_valid = 0, in_last = 0, rd_en = 0;
    reg [31:0] in_data = 0;
    wire in_ready, empty, rd_last;
    wire [32*RATIO-1:0] rd_data;
    wire [RATIO-1:0] rd_keep;
    width_up_fifo #(.IN_W(32), .RATIO(RATIO), .AW(1)) dut (
        .clk(clk), .rst_n(rst_n), .in_valid(in_valid), .in_ready(in_ready),
        .in_data(in_data), .in_last(in_last), .rd_en(rd_en), .empty(empty),
        .rd_data(rd_data), .rd_keep(rd_keep), .rd_last(rd_last)
    );

    // rd_en 在调用前已拉高。先判断读请求被接收，再检查同步读返回值。
    task check_read(input integer first_data, input integer lanes, input bit last);
        integer lane;
        begin
            @(posedge clk);
            if (empty !== 1'b0) $fatal(1, "expected a readable word");
            #1;
            if (rd_last !== last) $fatal(1, "wrong last, first=%0d", first_data);
            for (lane = 0; lane < RATIO; lane = lane + 1) begin
                if (rd_keep[lane] !== (lane < lanes)) $fatal(1, "wrong keep");
                if (lane < lanes && rd_data[lane*32 +: 32] !== first_data + lane)
                    $fatal(1, "wrong data, first=%0d lane=%0d", first_data, lane);
            end
        end
    endtask

    integer i;
    initial begin
        repeat (2) @(negedge clk);
        rst_n = 1;

        // 宽 FIFO 有两项，拼接寄存器还能多保管一项。连续送满这三个位置。
        for (i = 1; i <= 3*RATIO; i = i + 1) begin
            @(negedge clk);
            in_valid = 1;
            in_data = i;
            @(posedge clk);
            if (in_ready !== 1'b1) $fatal(1, "early stall at input %0d", i);
        end

        // 第四组只有一个窄字。发送者一直保持数据和 last，直到真的握手。
        @(negedge clk);
        in_data = 3*RATIO + 1;
        in_last = 1;
        repeat (3) begin
            @(posedge clk);
            if (in_ready !== 1'b0) $fatal(1, "accepted data while full");
        end

        // 满时读走第一项。fifo_sync 的 full 要在该上升沿后才会撤销。
        @(negedge clk);
        rd_en = 1;
        if (in_ready !== 1'b0) $fatal(1, "unexpected full bypass");
        check_read(1, RATIO, 0);
        @(negedge clk);
        rd_en = 0;
        @(posedge clk);
        if (in_ready !== 1'b1) $fatal(1, "lost simultaneous push and new input");
        @(negedge clk);
        in_valid = 0;
        rd_en = 1;
        check_read(1 + RATIO, RATIO, 0);
        check_read(1 + 2*RATIO, RATIO, 0);
        check_read(1 + 3*RATIO, 1, 1);
        if (empty !== 1'b1) $fatal(1, "extra word after drain");
        $display("PASS width_up_fifo 32->%0d", 32*RATIO);
        $finish;
    end
endmodule
