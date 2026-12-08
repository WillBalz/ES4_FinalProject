module score_sprite #(
    parameter int GAME_WIDTH = 316,
    parameter int GAME_HEIGHT = 240
) (
    input logic [9:0] column, row,
    input logic [15:0] score_bcd,
    output logic panel_on, ink_on
);
    localparam int X = GAME_WIDTH / 2 - 16;
    localparam int Y = GAME_HEIGHT / 2 - 5;

    logic [9:0] dx, dy;
    logic [3:0] digit;
    logic [14:0] glyph;

    assign dx = column - 10'(X);
    assign dy = row - 10'(Y);

    assign panel_on =
        column >= X - 4 && column < X + 36 &&
        row >= Y - 4 && row < Y + 14;

    always_comb begin
        // each digit takes up 8 horizontal pixels
        case(dx[4:3])
            0: digit = score_bcd[15:12];
            1: digit = score_bcd[11:8];
            2: digit = score_bcd[7:4];
            default: digit = score_bcd[3:0];
        endcase

        // 5 rows of 3 pixels
        case (digit)
            0: glyph = 15'b111_101_101_101_111;
            1: glyph = 15'b010_110_010_010_111;
            2: glyph = 15'b111_001_111_100_111;
            3: glyph = 15'b111_001_111_001_111;
            4: glyph = 15'b101_101_111_001_001;
            5: glyph = 15'b111_100_111_001_111;
            6: glyph = 15'b111_100_111_101_111;
            7: glyph = 15'b111_001_010_010_010;
            8: glyph = 15'b111_101_111_101_111;
            9: glyph = 15'b111_101_111_001_111;
            default: glyph = 0;
        endcase

        ink_on = 0;

        //enlarge each pixel in the "font" to take up 2x2 screen pixel block

        if (column >= X && row >= Y &&
            dx < 32 && dy < 10 && dx[2:1] < 3) begin
                ink_on = glyph[14 - (int'(dy[3:1]) * 3 + int'(dx[2:1]))];
        end
    end
endmodule