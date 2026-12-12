module result_banner #(
    parameter logic [103:0] WIN_TEXT = "PLAYER 1 WINS",
    parameter int TEXT_X = 164,
    parameter int TEXT_Y = 208
) (
    input logic pixel_clk,
    input logic [9:0] column, row,

    // 0 = tie, 1 = p1 win, 2 = p2 win
    input logic [1:0] winner,

    output logic panel_on,
    output wire ink_on
);

    localparam logic [103:0] TIE_TEXT = {"  ", "TIE GAME", "   "};

    function automatic logic [34:0] font(input logic [7:0] ch);
        case (ch)
            "P": font = 35'b11110_10001_10001_11110_10000_10000_10000;
            "L": font = 35'b10000_10000_10000_10000_10000_10000_11111;
            "A": font = 35'b01110_10001_10001_11111_10001_10001_10001;
            "Y": font = 35'b10001_10001_01010_00100_00100_00100_00100;
            "E": font = 35'b11111_10000_10000_11110_10000_10000_11111;
            "R": font = 35'b11110_10001_10001_11110_10100_10010_10001;
            "W": font = 35'b10001_10001_10001_10101_10101_10101_01010;
            "I": font = 35'b11111_00100_00100_00100_00100_00100_11111;
            "N": font = 35'b10001_11001_11001_10101_10011_10011_10001;
            "S": font = 35'b01111_10000_10000_01110_00001_00001_11110;
            "T": font = 35'b11111_00100_00100_00100_00100_00100_00100;
            "G": font = 35'b01110_10001_10000_10111_10001_10001_01110;
            "M": font = 35'b10001_11011_10101_10101_10001_10001_10001;
            "1": font = 35'b00100_01100_00100_00100_00100_00100_01110;
            "2": font = 35'b01110_10001_00001_00010_00100_01000_11111;
            "D": font = 35'b11110_10001_10001_10001_10001_10001_11110;
            default: font = 35'b0;
        endcase
    endfunction

    wire [4:0] pixel_y = row[4:0] - 5'(TEXT_Y);
    wire in_text_rows = row >= TEXT_Y && row < TEXT_Y + 28;

    logic [12:0] letter_ink_q;

    generate
        for (genvar i = 0; i < 13; i++) begin: letters
            localparam int LEFT = TEXT_X + i * 24;

            localparam logic [34:0] WIN_GLYPH =
                font(WIN_TEXT[(12-i)*8 +: 8]);

            localparam logic [34:0] TIE_GLYPH =
                font(TIE_TEXT[(12-i)*8 +: 8]);

            wire [34:0] glyph = (winner == 2'd0) ? TIE_GLYPH : ((i == 7) && (winner == 2'd2)) ? font("2") : WIN_GLYPH;

            wire [4:0] pixel_x = column[4:0] - 5'(LEFT);

            wire in_letter_columns = column >= LEFT && column < LEFT + 20;

            logic [4:0] glyph_row;
            logic glyph_pixel;

            always_comb begin
                case (pixel_y[4:2])
                    3'd0: glyph_row = glyph[34:30];
                    3'd1: glyph_row = glyph[29:25];
                    3'd2: glyph_row = glyph[24:20];
                    3'd3: glyph_row = glyph[19:15];
                    3'd4: glyph_row = glyph[14:10];
                    3'd5: glyph_row = glyph[9:5];
                    3'd6: glyph_row = glyph[4:0];
                    default: glyph_row = 5'b0;
                endcase

                case (pixel_x[4:2])
                    3'd0: glyph_pixel = glyph_row[4];
                    3'd1: glyph_pixel = glyph_row[3];
                    3'd2: glyph_pixel = glyph_row[2];
                    3'd3: glyph_pixel = glyph_row[1];
                    3'd4: glyph_pixel = glyph_row[0];
                    default: glyph_pixel = 1'b0;
                endcase
            end

            always_ff @(posedge pixel_clk) begin
                letter_ink_q[i] <= 
                    in_text_rows &&
                    in_letter_columns &&
                    glyph_pixel;
            end
        end
    endgenerate
            always_ff @(posedge pixel_clk) begin
                panel_on <= column >= 10'd144 && column < 10'd496 && row >= 10'd192 && row < 10'd256;
            end

            assign ink_on = |letter_ink_q;
endmodule