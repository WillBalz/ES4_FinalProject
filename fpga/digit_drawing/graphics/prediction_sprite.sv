module prediction_sprite #(
    parameter int X_OFFSET = 136,
    parameter int Y_OFFSET = -10
) (
    input logic [9:0] column, row,
    input logic [9:0] x_center, y_center,

    // recognizer (0 thru 9)
    input logic [3:0] digit,

    //hide result until recognition complete
    input logic valid,

    output logic ink_on
);
    logic signed [11:0] dx, dy;

    // like before, the digits use the 3 col by 5 row bitmap, so 15 total
    logic [14:0] glyph;

    // put the predicted digit on the right of the drawing pad
    // we can scale each bitmap pixel to 4x4 screen pixel
    assign dx = $signed({2'b00, column}) - ($signed({2'b00, x_center}) + $signed(12'(X_OFFSET)));
    assign dy = $signed({2'b00, row}) - ($signed({2'b00, y_center}) + $signed(12'(Y_OFFSET)));

    always_comb begin
        //same number bitmap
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

        ink_on = 1'b0;

        if (valid & 
            dx >= 0 && dx < 12 &&
            dy >= 0 && dy < 20) begin
                // ignore lowest two coord bits to get 4x4 pixel scaling from bitmap
                ink_on = glyph[14 - (int'(dy[4:2])*3 + int'(dx[3:2]))];
            end
    end
endmodule