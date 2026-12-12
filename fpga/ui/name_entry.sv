/*
 * name_entry.sv
 * Date started: Dec 11 2026
 * ES4 Final Project
 * Purpose: on-screen keyboard so a player can type their name with an NES controller.
 *          top.sv shows this after a round when a player makes the leaderboard.
 *
 * Controls:
 *   D-pad  moves the highlighted key (it wraps around the edges)
 *   A      types the highlighted key
 *   B      deletes the last character
 *   Start  finished: done pulses for one clock
 *
 * The screen has three parts, all drawn with font_rom at 2x size:
 *   title  8 characters at (192, 112), like "PLAYER 1"
 *   name   8 characters at (192, 192), with an underline where the next character goes
 *   keys   13 x 3 grid at (112, 288): A-M, then N-Z, then 0-9 - . space
 *
 * rgb comes out 3 pixel clocks after the column/row that made it.
 */

module name_entry (
    input logic clk,                    // pixel clock

    output wire [6:0] font_ch,
    output wire [3:0] font_row,
    input wire [15:0] font_bits,

    input logic reset,                  // clears the name and puts the cursor back on A

    // same order as controller_pair, already synchronized to clk
    // [7] A, [6] B, [5] Select, [4] Start, [3] Up, [2] Down, [1] Left, [0] Right
    input logic [7:0] buttons,

    // which pixel VGA is drawing right now
    input logic [9:0] column,
    input logic [9:0] row,

    // text shown above the name, [0] is the leftmost character
    input logic [55:0] title,
    input logic [5:0] color,            // color of the title and the name, RRGGBB

    // the typed name in ASCII, [0] is the first letter and unused slots are spaces
    output logic [55:0] name = {8{7'd32}},
    output logic [3:0] len = 0,         // how many characters are typed so far (0 to 8)
    output logic done = 0,              // one clock pulse when Start is pressed
    output logic [5:0] rgb = 0          // color of this pixel, RRGGBB
);
    localparam logic [6:0] SPACE = 7'd32;

    localparam logic [5:0] BLACK = 6'b00_00_00;
    localparam logic [5:0] WHITE = 6'b11_11_11;
    localparam logic [5:0] CURSOR_BLUE = 6'b00_01_11;

    // bit positions in buttons
    localparam int BUTTON_A = 7;
    localparam int BUTTON_B = 6;
    localparam int BUTTON_START = 4;
    localparam int BUTTON_UP = 3;
    localparam int BUTTON_DOWN = 2;
    localparam int BUTTON_LEFT = 1;
    localparam int BUTTON_RIGHT = 0;

    localparam int KEY_COLS = 13;
    localparam int KEY_ROWS = 3;


    // ---------------- typing ----------------

    logic [7:0] buttons_previous = 0;

    // pressed is a 1 clock pulse when a button goes down,
    // so holding a button only moves or types once
    wire [7:0] pressed = buttons & ~buttons_previous;

    // which key is highlighted
    logic [1:0] cursor_row = 0;
    logic [3:0] cursor_col = 0;

    // the character on the highlighted key, this is what A types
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
            // move the cursor, going off one edge comes back on the other side
            if (pressed[BUTTON_UP])
                cursor_row <= (cursor_row == 0) ? 2'(KEY_ROWS - 1) : cursor_row - 1'd1;
            if (pressed[BUTTON_DOWN])
                cursor_row <= (cursor_row == KEY_ROWS - 1) ? 2'd0 : cursor_row + 1'd1;
            if (pressed[BUTTON_LEFT])
                cursor_col <= (cursor_col == 0) ? 4'(KEY_COLS - 1) : cursor_col - 1'd1;
            if (pressed[BUTTON_RIGHT])
                cursor_col <= (cursor_col == KEY_COLS - 1) ? 4'd0 : cursor_col + 1'd1;

            // A adds the highlighted character if there's room, B deletes the last one
            if (pressed[BUTTON_A] && len < 8) begin
                for (int c = 0; c < 8; c++)
                    if (len == c)
                        name[c*7 +: 7] <= cursor_char;

                len <= len + 1'd1;
            end else if (pressed[BUTTON_B] && len != 0) begin
                for (int c = 0; c < 8; c++)
                    if (len == c + 1)
                        name[c*7 +: 7] <= SPACE;

                len <= len - 1'd1;
            end
        end
    end


    // ---------------- drawing ----------------

    // font_rom glyphs are 16x16 and we draw them at 2x, so every character gets a 32x32 cell.
    // in a position relative to a part's corner, [9:5] is which cell and [4:1] is which glyph pixel
    localparam int TEXT_X = 192;        // the title and the name share a left edge
    localparam int TITLE_Y = 112;
    localparam int NAME_Y = 192;
    localparam int KEYS_X = 112;
    localparam int KEYS_Y = 288;

    // pixel position relative to the top left corner of each part
    // left of or above a part these wrap around to big numbers, so the < checks fail there
    wire [9:0] keys_x = column - 10'(KEYS_X);
    wire [9:0] keys_y = row - 10'(KEYS_Y);
    wire [9:0] text_x = column - 10'(TEXT_X);
    wire [9:0] title_y = row - 10'(TITLE_Y);
    wire [9:0] name_y = row - 10'(NAME_Y);

    wire in_keys = keys_x < KEY_COLS * 32 && keys_y < KEY_ROWS * 32;
    wire in_name = text_x < 8 * 32 && name_y < 32;
    wire in_title = text_x < 8 * 32 && title_y < 32;

    // the character on the key under this pixel
    logic [6:0] drawn_key_char;

    keyboard_layout drawn_key (
        .key_row(keys_y[6:5]),
        .key_col(keys_x[8:5]),
        .ascii(drawn_key_char)
    );

    // the drawing is a 3 stage pipeline, the _1/_2 suffix says which stage a register belongs to
    // stage 1: which character is under this pixel, and which pixel of that character
    logic [6:0] glyph_char_1;
    logic [3:0] glyph_row_1, glyph_col_1;
    logic on_cursor_1, on_underline_1, is_text_1;

    // stage 2: the glyph row from font_rom, plus everything else delayed to match
    logic [15:0] glyph_bits, glyph_bits_2;
    logic [3:0] glyph_col_2;
    logic on_cursor_2, on_underline_2, is_text_2;

    assign font_ch = glyph_char_1;
    assign font_row = glyph_row_1;
    assign glyph_bits = font_bits;

    always_ff @(posedge clk) begin
        // stage 1
        if (in_keys) glyph_char_1 <= drawn_key_char;
        else if (in_name) glyph_char_1 <= name[text_x[7:5] * 7 +: 7];
        else if (in_title) glyph_char_1 <= title[text_x[7:5] * 7 +: 7];
        else glyph_char_1 <= SPACE;

        glyph_row_1 <= in_keys ? keys_y[4:1] : in_name ? name_y[4:1] : title_y[4:1];
        glyph_col_1 <= in_keys ? keys_x[4:1] : text_x[4:1];

        // blue box behind the highlighted key
        on_cursor_1 <= in_keys && keys_y[6:5] == cursor_row && keys_x[8:5] == cursor_col;
        // underline (bottom 4 pixels of the cell) in the slot where the next character will go
        on_underline_1 <= in_name && text_x[7:5] == len && name_y[4:1] >= 14;
        is_text_1 <= in_name || in_title;

        // stage 2
        glyph_bits_2 <= glyph_bits;
        glyph_col_2 <= glyph_col_1;
        on_cursor_2 <= on_cursor_1;
        on_underline_2 <= on_underline_1;
        is_text_2 <= is_text_1;

        // stage 3: pick the color
        // bit 15 of a glyph row is its leftmost pixel, so pixel c is bit 15 - c (which is ~c in 4 bits)
        if (glyph_bits_2[~glyph_col_2]) rgb <= is_text_2 ? color : WHITE;
        else if (on_cursor_2) rgb <= CURSOR_BLUE;
        else if (on_underline_2) rgb <= WHITE;
        else rgb <= BLACK;
    end
endmodule



// which ASCII character is printed on the key at (key_row, key_col)
// name_entry uses two of these: one for the highlighted key, one for the key being drawn
module keyboard_layout (
    input logic [1:0] key_row,
    input logic [3:0] key_col,
    output logic [6:0] ascii
);
    always_comb begin
        case (key_row)
            0: ascii = 7'd65 + key_col;                         // 'A' to 'M'
            1: ascii = 7'd78 + key_col;                         // 'N' to 'Z'
            default: begin
                if (key_col < 10) ascii = 7'd48 + key_col;      // '0' to '9'
                else if (key_col == 10) ascii = 7'd45;          // '-'
                else if (key_col == 11) ascii = 7'd46;          // '.'
                else ascii = 7'd32;                             // space
            end
        endcase
    end
endmodule