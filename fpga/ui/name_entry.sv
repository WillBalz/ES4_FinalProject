/*
 * name_entry.sv
 * Date started: Dec 11 2026
 * ES4 Final Project
 *
 * On screen keyboard for typing your name with the NES controller.
 * top.sv goes to this screen after a round if a player made the leaderboard.
 *
 * D-pad moves between keys, A types, B is backspace, Start when you're done
 *
 * NOTE: rgb is 3 clocks behind column/row (see pipeline at the bottom)
 */

module name_entry (
    input logic clk,                    // pixel clock

    // to/from font_rom
    output wire [6:0] font_ch,
    output wire [3:0] font_row,
    input wire [15:0] font_bits,

    input logic reset,

    // 7=A 6=B 5=Select 4=Start 3=Up 2=Down 1=Left 0=Right (same as controller_pair)
    // has to be synced to clk already
    input logic [7:0] buttons,

    // current VGA pixel
    input logic [9:0] column,
    input logic [9:0] row,

    input logic [55:0] title,           // "PLAYER 1" etc, leftmost letter is the low 7 bits
    input logic [5:0] color,            // title and name color

    output logic [55:0] name = {8{7'd32}},  // ASCII, same order as title, empty spots are spaces
    output logic [3:0] len = 0,         // letters typed so far, 0-8
    output logic done = 0,              // high for 1 clock when Start is pressed
    output logic [5:0] rgb = 0
);
    localparam logic [6:0] SPACE = 7'd32;

    // RRGGBB
    localparam logic [5:0] BLACK = 6'b00_00_00;
    localparam logic [5:0] WHITE = 6'b11_11_11;
    localparam logic [5:0] CURSOR_BLUE = 6'b00_01_11;

    localparam int BUTTON_A = 7;
    localparam int BUTTON_B = 6;
    localparam int BUTTON_START = 4;
    localparam int BUTTON_UP = 3;
    localparam int BUTTON_DOWN = 2;
    localparam int BUTTON_LEFT = 1;
    localparam int BUTTON_RIGHT = 0;

    localparam int KEY_COLS = 13;
    localparam int KEY_ROWS = 3;


    // typing

    logic [7:0] buttons_previous = 0;

    // only high on the first clock of a press, otherwise holding A fills the whole name
    wire [7:0] pressed = buttons & ~buttons_previous;

    // selected key
    logic [1:0] cursor_row = 0;
    logic [3:0] cursor_col = 0;

    logic [6:0] cursor_char;

    keyboard_layout cursor_key (
        .key_row(cursor_row),
        .key_col(cursor_col),
        .ascii(cursor_char)
    );

    always_ff @(posedge clk) begin
        buttons_previous <= buttons;
        done <= pressed[BUTTON_START] && !reset;

        if (reset) begin
            name <= {8{SPACE}};
            len <= 0;
            cursor_row <= 0;
            cursor_col <= 0;
        end else begin
            // wraps around at the edges
            if (pressed[BUTTON_UP])
                cursor_row <= (cursor_row == 0) ? 2'(KEY_ROWS - 1) : cursor_row - 1'd1;
            if (pressed[BUTTON_DOWN])
                cursor_row <= (cursor_row == KEY_ROWS - 1) ? 2'd0 : cursor_row + 1'd1;
            if (pressed[BUTTON_LEFT])
                cursor_col <= (cursor_col == 0) ? 4'(KEY_COLS - 1) : cursor_col - 1'd1;
            if (pressed[BUTTON_RIGHT])
                cursor_col <= (cursor_col == KEY_COLS - 1) ? 4'd0 : cursor_col + 1'd1;

            if (pressed[BUTTON_A] && len < 8) begin
                // write the letter into slot number len
                for (int c = 0; c < 8; c++)
                    if (len == c)
                        name[c*7 +: 7] <= cursor_char;

                len <= len + 1'd1;
            end else if (pressed[BUTTON_B] && len != 0) begin
                // backspace
                for (int c = 0; c < 8; c++)
                    if (len == c + 1)
                        name[c*7 +: 7] <= SPACE;

                len <= len - 1'd1;
            end
        end
    end


    // drawing

    // letters are 16x16 in font_rom but drawn 2x, so 32x32 on screen.
    // for the x/y offsets below, [9:5] = which letter, [4:1] = which pixel of the letter
    // (dropping bit 0 is what makes it 2x)

    // top left corners
    localparam int TEXT_X = 192;        // title and name both start here
    localparam int TITLE_Y = 112;
    localparam int NAME_Y = 192;
    localparam int KEYS_X = 112;
    localparam int KEYS_Y = 288;

    // offset from each corner
    // these underflow to a huge number if the pixel is left of/above the corner, so only need to check <
    wire [9:0] keys_x = column - 10'(KEYS_X);
    wire [9:0] keys_y = row - 10'(KEYS_Y);
    wire [9:0] text_x = column - 10'(TEXT_X);
    wire [9:0] title_y = row - 10'(TITLE_Y);
    wire [9:0] name_y = row - 10'(NAME_Y);

    wire in_keys = keys_x < KEY_COLS * 32 && keys_y < KEY_ROWS * 32;
    wire in_name = text_x < 8 * 32 && name_y < 32;
    wire in_title = text_x < 8 * 32 && title_y < 32;

    // key at the current pixel
    logic [6:0] drawn_key_char;

    keyboard_layout drawn_key (
        .key_row(keys_y[6:5]),
        .key_col(keys_x[8:5]),
        .ascii(drawn_key_char)
    );

    // pipeline registers, _1 and _2 are the stage number
    logic [6:0] glyph_char_1;
    logic [3:0] glyph_row_1, glyph_col_1;
    logic on_cursor_1, on_underline_1, is_text_1;

    logic [15:0] glyph_bits, glyph_bits_2;
    logic [3:0] glyph_col_2;
    logic on_cursor_2, on_underline_2, is_text_2;

    assign font_ch = glyph_char_1;
    assign font_row = glyph_row_1;
    assign glyph_bits = font_bits;

    always_ff @(posedge clk) begin
        // stage 1: find which letter this is and where we are in it
        if (in_keys) glyph_char_1 <= drawn_key_char;
        else if (in_name) glyph_char_1 <= name[text_x[7:5] * 7 +: 7];
        else if (in_title) glyph_char_1 <= title[text_x[7:5] * 7 +: 7];
        else glyph_char_1 <= SPACE;

        glyph_row_1 <= in_keys ? keys_y[4:1] : in_name ? name_y[4:1] : title_y[4:1];
        glyph_col_1 <= in_keys ? keys_x[4:1] : text_x[4:1];

        on_cursor_1 <= in_keys && keys_y[6:5] == cursor_row && keys_x[8:5] == cursor_col;
        // underline where the next letter goes
        on_underline_1 <= in_name && text_x[7:5] == len && name_y[4:1] >= 14;
        is_text_1 <= in_name || in_title;

        // stage 2: save the row from font_rom, delay everything else to match
        glyph_bits_2 <= glyph_bits;
        glyph_col_2 <= glyph_col_1;
        on_cursor_2 <= on_cursor_1;
        on_underline_2 <= on_underline_1;
        is_text_2 <= is_text_1;

        // stage 3: color
        // bit 15 is the leftmost pixel so the index is backwards (~c is the same as 15 - c)
        if (glyph_bits_2[~glyph_col_2]) rgb <= is_text_2 ? color : WHITE;
        else if (on_cursor_2) rgb <= CURSOR_BLUE;
        else if (on_underline_2) rgb <= WHITE;
        else rgb <= BLACK;
    end
endmodule



// key position to ASCII
// used twice, once for the selected key and once for drawing
module keyboard_layout (
    input logic [1:0] key_row,
    input logic [3:0] key_col,
    output logic [6:0] ascii
);
    always_comb begin
        case (key_row)
            0: ascii = 7'd65 + key_col;     // A-M
            1: ascii = 7'd78 + key_col;     // N-Z
            default: begin
                if (key_col < 10) ascii = 7'd48 + key_col;      // 0-9
                else if (key_col == 10) ascii = 7'd45;          // -
                else if (key_col == 11) ascii = 7'd46;          // .
                else ascii = 7'd32;                             // space
            end
        endcase
    end
endmodule
