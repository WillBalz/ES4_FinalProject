module top_mathtest (
    input  logic clk,
    output logic pll,
    output logic [5:0] rgb,
    output logic hsync,
    output logic vsync,
    output logic gnd,
    output logic [1:0] difficulty,
    output logic difficulty_valid
);
    localparam logic [5:0] QUESTION_ID = 6'd5;
    localparam int TEXT_WIDTH = 160;
    localparam int LEFT_X = (640 - TEXT_WIDTH) / 2;
    localparam int TOP_Y = 224;
    localparam int BOTTOM_Y = TOP_Y + 32;

    logic pixel_clk;
    logic raw_hsync, raw_vsync;
    logic [9:0] row, col;

    assign pll = pixel_clk;
    assign gnd = 1'b0;

    mypll oscillator (
        .clock_in(clk),
        .clock_out(pixel_clk),
        .locked()
    );

    vgaSignalProcessing timing (
        .clk(pixel_clk),
        .valid(),
        .row(row),
        .col(col),
        .HSYNC(raw_hsync),
        .VSYNC(raw_vsync)
    );

    // Read the question's 16 glyph slots during horizontal blanking.
    logic fetch;
    logic [9:0] next_row;
    logic [20:0] glyph;
    logic glyph_ready;

    assign fetch = (col >= 10'd672) && (col < 10'd688);
    assign next_row = (row == 10'd524) ? 10'd0 : row + 10'd1;

    Q_Display question_data (
        .pixel_clk(pixel_clk),
        .frame_latch(row == 10'd480 && col == 10'd16),
        .qid(QUESTION_ID),
        .glyph_read(fetch),
        .glyph_slot(col[3:0]),
        .glyph_word(glyph),
        .glyph_valid(glyph_ready),
        .shown_qid(),
        .shown_difficulty(difficulty),
        .shown_valid(difficulty_valid)
    );

    // Match the one-clock latency of the glyph ROM.
    logic [3:0] slot;
    logic [4:0] line_in_text;
    logic line_has_text;

    always_ff @(posedge pixel_clk) begin
        if (fetch) begin
            slot <= col[3:0];
            line_in_text <= 5'(next_row - TOP_Y);
            line_has_text <= (next_row >= TOP_Y) && (next_row < BOTTOM_Y);
        end
    end

    // Glyph word: [20:13] x, [12:8] y, [7] small, [6:0] character.
    logic [6:0] font_character;
    logic [5:0] glyph_dy;
    logic [3:0] font_row;
    logic [15:0] font_bits, glyph_pixels;
    logic glyph_on_line;

    assign font_character = (glyph[6:0] == 7'd124) ? 7'd127 : glyph[6:0];
    assign glyph_dy = {1'b0, line_in_text} - {1'b0, glyph[12:8]};
    assign glyph_on_line = line_has_text && (glyph[6:0] != 7'd0) &&
                           (glyph_dy < (glyph[7] ? 6'd8 : 6'd16));
    assign font_row = glyph[7] ? {glyph_dy[2:0], 1'b0} : glyph_dy[3:0];

    font_rom math_font (
        .ch(font_character),
        .row(font_row),
        .bits(font_bits)
    );

    // Put the leftmost pixel in bit zero. Small glyphs use every
    // other row and column of the 16x16 font bitmap.
    always_comb begin
        glyph_pixels = '0;
        if (glyph[7]) begin
            for (int x = 0; x < 8; x++)
                glyph_pixels[x] = font_bits[15 - 2*x];
        end else begin
            for (int x = 0; x < 16; x++)
                glyph_pixels[x] = font_bits[15 - x];
        end
    end

    logic [15:0] glyph_pixels_q;
    logic [7:0] glyph_x_q;
    logic [3:0] font_slot, placed_slot;
    logic font_ready = 1'b0;
    logic placed_ready = 1'b0;
    logic [TEXT_WIDTH-1:0] placed_pixels, combined_pixels;
    logic [TEXT_WIDTH-1:0] working_line;
    logic [TEXT_WIDTH-1:0] text_line = '0;

    assign combined_pixels = (placed_slot == 4'd0)
                           ? placed_pixels
                           : (working_line | placed_pixels);

    always_ff @(posedge pixel_clk) begin
        font_ready <= glyph_ready;
        glyph_pixels_q <= glyph_on_line ? glyph_pixels : 16'd0;
        glyph_x_q <= glyph[20:13];
        font_slot <= slot;

        placed_ready <= font_ready;
        placed_pixels <= TEXT_WIDTH'(glyph_pixels_q) << glyph_x_q;
        placed_slot <= font_slot;

        if (placed_ready) begin
            working_line <= combined_pixels;
            if (placed_slot == 4'd15)
                text_line <= combined_pixels;
        end
    end

    // Delay RGB and sync by the same number of pixel clocks.
    logic [7:0] pixel_index;
    logic inside_text;
    logic pixel_hsync, pixel_vsync;

    always_ff @(posedge pixel_clk) begin
        pixel_index <= 8'(col - LEFT_X);
        inside_text <= (col >= LEFT_X) && (col < LEFT_X + TEXT_WIDTH) &&
                       (row >= TOP_Y) && (row < BOTTOM_Y);
        pixel_hsync <= raw_hsync;
        pixel_vsync <= raw_vsync;

        rgb <= (inside_text && text_line[pixel_index]) ? 6'h3f : 6'h00;
        hsync <= pixel_hsync;
        vsync <= pixel_vsync;
    end
endmodule