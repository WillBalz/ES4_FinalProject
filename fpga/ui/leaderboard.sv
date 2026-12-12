/*
 * leaderboard.sv
 * Date started: Dec 11 2026
 * ES4 Final Project
 * Purpose: keeps the top 5 scores with names and draws the "HIGH SCORES" screen.
 *
 * Adding a score: pulse insert for one clock with name, score and tag.
 *   1. the score gets converted to decimal digits (double dabble, 15 clocks)
 *   2. it slides into its rank; everyone below moves down one and the old 5th place falls off
 *   3. its line of text gets written into text_ram (16 clocks)
 * so give it about 32 clocks before the next insert (top.sv waits at least a frame).
 * Ties keep the older score on top. A score of 0 never gets on, it doesn't beat an empty line.
 *
 * Why text_ram: keeping every name in flip-flops made the chip 103% full. Instead the 5 lines
 * of text sit in block RAM and never move. The flip-flops only remember, for each rank, its
 * score, its tag and which text_ram line has its text. Moving ranks around only moves those.
 *
 * rgb comes out 4 pixel clocks after the column/row that made it.
 */

module leaderboard (
    input logic clk,                    // pixel clock

    output wire [6:0] font_ch,
    output wire [3:0] font_row,
    input wire [15:0] font_bits,
    output wire busy,
    // adding a score
    input logic insert,                 // one clock pulse
    input logic [55:0] name,        // ASCII, [0] is the first letter (same as name_entry)
    input logic [13:0] score,
    input logic [1:0] tag,              // 1 = player 1, 2 = player 2: that line is drawn in their color
    input logic clear_tags,             // turn every line back to white (top.sv does this each round)

    // which pixel VGA is drawing right now
    input logic [9:0] column,
    input logic [9:0] row,

    output logic [13:0] min_score,      // 5th place score, a new score has to beat this to get on
    output logic [5:0] rgb = 0          // color of this pixel, RRGGBB
);
    localparam logic [6:0] SPACE = 7'd32;
    localparam logic [6:0] DASH = 7'd45;

    localparam logic [5:0] BLACK = 6'b00_00_00;
    localparam logic [5:0] WHITE = 6'b11_11_11;
    localparam logic [5:0] TITLE_YELLOW = 6'b11_11_00;
    localparam logic [5:0] PLAYER1_CYAN = 6'b00_11_11;     // same colors top.sv uses for the players
    localparam logic [5:0] PLAYER2_ORANGE = 6'b11_10_00;


    // ---------------- the table ----------------

    // rank 0 is first place. each rank's info is packed side by side:
    //   rank_score[r*14 +: 14]    its score
    //   rank_text_row[r*3 +: 3]   which line of text_ram holds its name and score
    //   rank_tag[r*2 +: 2]        which player just got it (0 = nobody this round)
    // at power on every rank is empty (score 0) and rank r uses text_ram line r
    logic [69:0] rank_score = '0;
    logic [14:0] rank_text_row = {3'd4, 3'd3, 3'd2, 3'd1, 3'd0};
    logic [9:0] rank_tag = '0;

    // each line of text is 16 characters, so a character's address is {line, column}:
    //   column 0       rank number (not stored, drawn from the rank instead)
    //   columns 2-9    name
    //   columns 11-15  score, right aligned without leading zeros
    // empty lines start out as just a "-" where the name goes
    logic [6:0] text_ram [0:127];
    initial for (int a = 0; a < 128; a++) text_ram[a] = (a % 16 == 2) ? DASH : SPACE;

    assign min_score = rank_score[4*14 +: 14];

    // the score being added, saved when insert pulses
    logic [55:0] new_name;
    logic [13:0] new_score;
    logic [1:0] new_tag;

    // double dabble turns binary into decimal digits: shift left 14 times, and before each shift
    // add 3 to any digit that is 5 or more. [33:14] ends up holding 5 decimal digits (BCD).
    logic [33:0] dabble;
    logic [3:0] dabble_steps = 0;       // counts down 15 -> 1

    wire [19:0] new_score_bcd = dabble[33:14];

    // the decimal digits with 3 added to each one that is 5 or more
    wire [19:0] bcd_plus3 = {
        (new_score_bcd[19:16] >= 5) ? new_score_bcd[19:16] + 4'd3 : new_score_bcd[19:16],
        (new_score_bcd[15:12] >= 5) ? new_score_bcd[15:12] + 4'd3 : new_score_bcd[15:12],
        (new_score_bcd[11:8]  >= 5) ? new_score_bcd[11:8]  + 4'd3 : new_score_bcd[11:8],
        (new_score_bcd[7:4]   >= 5) ? new_score_bcd[7:4]   + 4'd3 : new_score_bcd[7:4],
        (new_score_bcd[3:0]   >= 5) ? new_score_bcd[3:0]   + 4'd3 : new_score_bcd[3:0]
    };

    // writing the new line of text, one character per clock
    logic [4:0] chars_left = 0;         // counts down 16 -> 1 while writing
    assign busy = (dabble_steps != 0) || (chars_left != 0);
    logic [2:0] write_row;              // which text_ram line gets the new text
    wire [3:0] write_col = 4'(5'd16 - chars_left);

    // the line that falls off the bottom gets reused for the new score
    wire [2:0] freed_row = rank_text_row[4*3 +: 3];

    logic [6:0] write_char;             // the character that goes in column write_col
    always_comb begin
        write_char = SPACE;

        // name in columns 2-9
        for (int c = 0; c < 8; c++)
            if (write_col == c + 2) write_char = new_name[c * 7 +: 7];

        // digit d (0 = ones) goes in column 15 - d, but skip zeros in front of the number
        for (int d = 0; d < 5; d++)
            if (write_col == 15 - d && (d == 0 || (new_score_bcd >> (d * 4)) != 0))
                write_char = 7'd48 + new_score_bcd[d*4 +: 4];
    end

    always_ff @(posedge clk) begin
        if (insert && !busy) begin
            new_name <= name;
            new_score <= score;
            new_tag <= tag;
            dabble <= {20'd0, score};
            dabble_steps <= 15;
        end else if (dabble_steps > 1) begin
            dabble <= {bcd_plus3, dabble[13:0]} << 1;
            dabble_steps <= dabble_steps - 1'd1;
        end else if (dabble_steps == 1) begin
            dabble_steps <= 0;

            // only do anything if it beats 5th place
            if (new_score > rank_score[4*14 +: 14]) begin
                write_row <= freed_row;
                chars_left <= 16;

                // every rank the new score beats moves down one,
                // and the highest rank it beats becomes the new score's spot
                for (int r = 4; r > 0; r--) begin
                    if (new_score > rank_score[r*14 +: 14]) begin
                        if (new_score > rank_score[(r-1)*14 +: 14]) begin
                            // the rank above is also beaten, so take its info
                            rank_score[r*14 +: 14] <= rank_score[(r-1)*14 +: 14];
                            rank_text_row[r*3 +: 3] <= rank_text_row[(r-1)*3 +: 3];
                            rank_tag[r*2 +: 2] <= rank_tag[(r-1)*2 +: 2];
                        end else begin
                            // the rank above wins, so the new score goes here
                            rank_score[r*14 +: 14] <= new_score;
                            rank_text_row[r*3 +: 3] <= freed_row;
                            rank_tag[r*2 +: 2] <= new_tag;
                        end
                    end
                end

                // first place has nobody above it
                if (new_score > rank_score[0 +: 14]) begin
                    rank_score[0 +: 14] <= new_score;
                    rank_text_row[0 +: 3] <= freed_row;
                    rank_tag[0 +: 2] <= new_tag;
                end
            end
        end

        if (chars_left != 0) begin
            text_ram[{write_row, write_col}] <= write_char;
            chars_left <= chars_left - 1'd1;
        end

        if (clear_tags) rank_tag <= '0;
    end


    // ---------------- drawing ----------------

    // font_rom glyphs are 16x16 and we draw them at 2x, so every character gets a 32x32 cell.
    // in a position relative to a part's corner, [9:5] is which cell and [4:1] is which glyph pixel
    // "HIGH SCORES" goes at (144, 48), then the 5 lines start at (64, 128) and are 64 pixels apart
    localparam int TITLE_X = 144;
    localparam int TITLE_Y = 48;
    localparam int LIST_X = 64;
    localparam int LIST_Y = 128;

    // a string literal keeps its first letter in the top byte
    localparam logic [87:0] TITLE = "HIGH SCORES";

    // pixel position relative to the top left corner of each part
    // left of or above a part these wrap around to big numbers, so the < checks fail there
    wire [9:0] title_x = column - 10'(TITLE_X);
    wire [9:0] title_y = row - 10'(TITLE_Y);
    wire [9:0] list_x = column - 10'(LIST_X);
    wire [9:0] list_y = row - 10'(LIST_Y);

    wire in_title = title_x < 11 * 32 && title_y < 32;
    // each line is 64 pixels tall but only the top 32 have text (list_y[5] = 0)
    wire in_list = list_x < 16 * 32 && list_y < 5 * 64 && !list_y[5];

    // which rank this line of the screen shows, and that rank's text_ram line and tag
    wire [2:0] line_rank = list_y[8:6];
    logic [2:0] line_text_row;
    logic [1:0] line_tag;
    always_comb begin
        line_text_row = 0;
        line_tag = 0;
        for (int r = 0; r < 5; r++) begin
            if (line_rank == r) begin
                line_text_row = rank_text_row[r*3 +: 3];
                line_tag = rank_tag[r*2 +: 2];
            end
        end
    end

    // the drawing is a 4 stage pipeline, the _1/_2/_3 suffix says which stage a register belongs to
    // stage 1: the character from text_ram, plus where we are
    logic [6:0] text_char_1;
    logic [2:0] line_rank_1;
    logic [3:0] char_col_1;             // which of the 16 characters across
    logic [3:0] glyph_row_1, glyph_col_1;
    logic in_title_1, in_list_1;
    logic [1:0] line_tag_1;

    // stage 2: the character to draw and its color
    logic [6:0] glyph_char_2;
    logic [5:0] ink_color_2;
    logic [3:0] glyph_row_2, glyph_col_2;

    // stage 3: the glyph row from font_rom
    logic [15:0] glyph_bits, glyph_bits_3;
    logic [3:0] glyph_col_3;
    logic [5:0] ink_color_3;

    assign font_ch = glyph_char_2;
    assign font_row = glyph_row_2;
    assign glyph_bits = font_bits;

    always_ff @(posedge clk) begin
        // stage 1
        text_char_1 <= text_ram[{line_text_row, list_x[8:5]}];
        line_rank_1 <= line_rank;
        char_col_1 <= in_title ? title_x[8:5] : list_x[8:5];
        glyph_row_1 <= in_title ? title_y[4:1] : list_y[4:1];
        glyph_col_1 <= in_title ? title_x[4:1] : list_x[4:1];
        in_title_1 <= in_title;
        in_list_1 <= in_list;
        line_tag_1 <= line_tag;

        // stage 2
        if (in_title_1) glyph_char_2 <= TITLE[(4'd10 - char_col_1) * 8 +: 7];
        else if (in_list_1 && char_col_1 == 0) glyph_char_2 <= 7'd49 + line_rank_1;  // '1' to '5'
        else if (in_list_1) glyph_char_2 <= text_char_1;
        else glyph_char_2 <= SPACE;

        if (in_title_1) ink_color_2 <= TITLE_YELLOW;
        else if (line_tag_1 == 1) ink_color_2 <= PLAYER1_CYAN;
        else if (line_tag_1 == 2) ink_color_2 <= PLAYER2_ORANGE;
        else ink_color_2 <= WHITE;

        glyph_row_2 <= glyph_row_1;
        glyph_col_2 <= glyph_col_1;

        // stage 3
        glyph_bits_3 <= glyph_bits;
        glyph_col_3 <= glyph_col_2;
        ink_color_3 <= ink_color_2;

        // stage 4: pick the color
        // bit 15 of a glyph row is its leftmost pixel, so pixel c is bit 15 - c (which is ~c in 4 bits)
        rgb <= glyph_bits_3[~glyph_col_3] ? ink_color_3 : BLACK;
    end
endmodule
