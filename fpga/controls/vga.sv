module vga (
    input logic pixel_clk,
    output logic [9:0] column = 10'd0,
    output logic [9:0] row = 10'd0,
    output logic hsync,
    output logic vsync,
    output logic visible
);

// a full line has 800 pixel clocks including blanking
// a full frame has 525 lines including blanking
always_ff @(posedge pixel_clk) begin
    if (column == 10'd799) begin
        column <= 10'd0;

        // only move to the next row when the current line ends
        if (row == 10'd524)
            row <= 10'd0;
        else
            row <= row + 1'b1;
    end else begin
        column <= column + 1'b1;
    end
end

assign hsync = !(column >= 10'd656 && column < 10'd752);
assign vsync = !(row >= 10'd490 && row < 10'd492);


assign visible = (column < 10'd640) && (row < 10'd480);


endmodule
