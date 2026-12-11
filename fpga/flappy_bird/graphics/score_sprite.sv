module score_sprite #(
    // area for one player's game 
    // these are just default values that an instance can override
    parameter int GAME_WIDTH = 316,
    parameter int GAME_HEIGHT = 240,

    parameter int DIGITS = 4,
    parameter int X = GAME_WIDTH / 2 - 16,
    parameter int Y = GAME_HEIGHT / 2 - 5,

    parameter int DECIMAL_AFTER = 0
) (
    /* the pixels for this sprite are drawn in local game coords
    so like column = 0 means the left edge of THIS player's 
    game area, no matter where it appears on the monitor */
    input logic [9:0] column, row,

    // bcd = binary-coded decimal like we discussed in class
    // [15:12] thousands, [11:8] hundreds, etc
    input logic [DIGITS*4-1:0] score_bcd,

    /* 
    panel_on is just for the small score background rectangle
    we obv need these variables so we can render elements
    at the right time for VGA 
    */
    // ink_on is each pixel for the actual font of the digits 
    output logic panel_on, ink_on,

    output wire [DIGITS-1:0] digit_ink_out,
    output wire decimal_ink_out
);

    // lets make a function to convert decimal digits to bitmaps
    function automatic logic [14:0] font(
        input logic [3:0] digit
    );
        case (digit)
            0: font = 15'b111_101_101_101_111;
            1: font = 15'b010_110_010_010_111;
            2: font = 15'b111_001_111_100_111;
            3: font = 15'b111_001_111_001_111;
            4: font = 15'b101_101_111_001_001;
            5: font = 15'b111_100_111_001_111;
            6: font = 15'b111_100_111_101_111;
            7: font = 15'b111_001_010_010_010;
            8: font = 15'b111_101_111_101_111;
            9: font = 15'b111_101_111_001_111;
            default: font = 15'b0;
        endcase
    endfunction

    assign panel_on =
        column >= X - 4 && column < X + DIGITS * 8 + 4 &&
        row >= Y - 4 && row < Y + 14;

    // only 4 low bits are needed within the 10 pixel height of this scoreboard
    // because the range check doesnt allow anything outside that area
    wire [3:0] pixel_y = row[3:0] - 4'(Y);
    wire in_text_rows = row >= Y && row < Y + 10;

    wire [DIGITS-1:0] digit_ink;

    //give each digit a constant position and constant BCD slice
    // removes selection of digits by coordinate before the font LUT
    generate 
        // digit_slots is literally just a name
        for (genvar i = 0; i < DIGITS; i++) begin : digit_slots
            localparam int LEFT = X + i * 8;

            wire[14:0] glyph = font(score_bcd[(DIGITS - 1 - i)*4 +: 4]);

            // 8 px per slot, so only 3 position bits necessary
            wire [2:0] pixel_x = column[2:0] - 3'(LEFT);

            wire in_slot = column >= LEFT && column < LEFT + 8;

            logic [2:0] glyph_row;
            logic glyph_pixel;

            always_comb begin
                // get one of the five bitmap rows
                case (pixel_y[3:1])
                    3'd0: glyph_row = glyph[14:12];
                    3'd1: glyph_row = glyph[11:9];
                    3'd2: glyph_row = glyph[8:6];
                    3'd3: glyph_row = glyph[5:3];
                    3'd4: glyph_row = glyph[2:0];
                    default: glyph_row = 3'b000;
                endcase

                // get a column and fourth column is spacing
                case (pixel_x[2:1])
                    2'd0: glyph_pixel = glyph_row[2];
                    2'd1: glyph_pixel = glyph_row[1];
                    2'd2: glyph_pixel = glyph_row[0];
                    default: glyph_pixel = 1'b0;
                endcase
            end
            assign digit_ink[i] = in_slot && in_text_rows && glyph_pixel;
        end
    endgenerate

    wire decimal_ink;

    generate
        if (DECIMAL_AFTER > 0 && DECIMAL_AFTER < DIGITS) begin: decimal
        // a 2x2 point in the spacing after the selected digit
        assign decimal_ink =
            column >= X + DECIMAL_AFTER * 8 - 2 &&
            column < X + DECIMAL_AFTER * 8 &&
            row >= Y + 8 && row < Y + 10;
        end else begin: no_decimal
            assign decimal_ink = 1'b0;
        end
    endgenerate

    assign digit_ink_out = digit_ink;
    assign decimal_ink_out = decimal_ink;
                    // bitwise or
    assign ink_on = (|digit_ink) || decimal_ink;
endmodule