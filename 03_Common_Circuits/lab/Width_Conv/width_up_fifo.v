// 单时钟窄写宽读 FIFO。先到的窄字占低位，in_last 可以提前结束本组。
// 输入按 valid/ready 握手；读端沿用 fifo_sync 的同步读接口。
// rd_en && !empty 的上升沿之后，rd_data、rd_keep、rd_last 一起更新。
module width_up_fifo #(
    parameter IN_W  = 32,
    parameter RATIO = 3,     // 每个宽字的窄字槽数，至少为 1
    parameter AW    = 2      // FIFO 可存 2^AW 个宽字，AW 至少为 1
)(
    input                       clk,
    input                       rst_n,
    input                       in_valid,
    output                      in_ready,
    input      [IN_W-1:0]       in_data,
    input                       in_last,
    input                       rd_en,
    output                      empty,
    output     [IN_W*RATIO-1:0] rd_data,
    output     [RATIO-1:0]      rd_keep,
    output                      rd_last
);
    wire                    word_valid, fifo_full;
    wire [IN_W*RATIO-1:0]   word_data;
    wire [RATIO-1:0]        word_keep;
    wire                    word_last;

    // FIFO 满时，拼好的字留在 width_up，直到 FIFO 能接收它。
    width_up #(.IN_W(IN_W), .RATIO(RATIO)) u_pack (
        .clk(clk), .rst_n(rst_n),
        .in_valid(in_valid), .in_ready(in_ready), .in_data(in_data), .in_last(in_last),
        .out_valid(word_valid), .out_ready(!fifo_full),
        .out_data(word_data), .out_keep(word_keep), .out_last(word_last)
    );

    // fifo_sync 内部用 wr_en && !full 决定是否写入，正好对应宽字握手。
    fifo_sync #(.DW(1 + RATIO + IN_W*RATIO), .AW(AW)) u_fifo (
        .clk(clk), .rst_n(rst_n),
        .wr_en(word_valid), .wdata({word_last, word_keep, word_data}),
        .rd_en(rd_en), .rdata({rd_last, rd_keep, rd_data}),
        .full(fifo_full), .empty(empty), .count()
    );
endmodule
