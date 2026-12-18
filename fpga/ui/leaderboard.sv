/*
 * leaderboard.sv
 * Date started: Dec 11 2026
 * ES4 Final Project
 *
 * Stores the top 5 scores + names and draws the HIGH SCORES screen.
 *
 * To add a score, pulse insert for 1 clock with name, score and tag set.
 * Takes about 32 clocks to finish (15 to convert to decimal, 1 per character to write the text).
 * Inserts while busy are ignored
 *
 * If it's a tie the older score stays on top and 0 never makes the board
 *
 * We had all the names in flip flops at first but that put the chip at 103%, so the
 * text is in block RAM now. The text never moves, each rank just stores which line it uses.
 *
 * NOTE: rgb is 4 clocks behind column/row
 */

module leaderboard (
    input logic clk,                    // pixel clock

    // to/from font_rom
    output wire [6:0] font_ch,
    output wire [3:0] font_row,
    input wire [15:0] font_bits,
    output wire busy,

    input logic insert,
    input logic [55:0] name,        // ASCII, same format as name_entry
    input logic [13:0] score,
    input logic [1:0] tag,              // 1 = player 1, 2 = player 2, sets the color of the line
    input logic clear_tags,             // makes all the lines white again, top.sv does this every round

    // current VGA pixel
    input logic [9:0] column,
    input logic [9:0] row,

    output logic [13:0] min_score,      // score to beat (5th place)
    output logic [5:0] rgb = 0
);
    localparam logic [6:0] SPACE = 7'd32;
    localparam logic [6:0] DASH = 7'd45;

    // RRGGBB
    localparam logic [5:0] BLACK = 6'b00_00_00;
    localparam logic [5:0] WHITE = 6'b11_11_11;
    localparam logic [5:0] TITLE_YELLOW = 6'b11_11_00;
    localparam logic [5:0] PLAYER1_CYAN = 6'b00_11_11;     // match the player colors in top.sv
    localparam logic [5:0] PLAYER2_ORANGE = 6'b11_10_00;


    // score table

    // rank 0 = 1st place, rank 4 = 5th
    logic [69:0] rank_score = '0;                                   // 14 bits each
    logic [14:0] rank_text_row = {3'd4, 3'd3, 3'd2, 3'd1, 3'd0};    // 3 bits each, line in text_ram
    logic [9:0] rank_tag = '0;                                      // 2 bits each, 0 = not from this round

    // 16 characters per line, address is {line, column}
    // name is in columns 2-9, score is in 11-15 (right aligned)
    // column 0 is for the rank number but that gets added when drawing, it's not stored here
    logic [6:0] text_ram [0:127];
    // empty lines just show a dash
    initial for (int a = 0; a < 128; a++) text_ram[a] = (a % 16 == 2) ? DASH : SPACE;

    assign min_score = rank_score[4*14 +: 14];

    // inputs get saved here on insert
    logic [55:0] new_name;
    logic [13:0] new_score;
    logic [1:0] new_tag;

    // double dabble, converts score to BCD
    // 14 shifts, and before each shift any digit >= 5 gets 3 added. answer ends up in the top 20 bits
    logic [33:0] dabble;
    logic [3:0] dabble_steps = 0;       // 15 down to 1, 0 = not running

    wire [19:0] new_score_bcd = dabble[33:14];

    // the add 3 part
    wire [19:0] bcd_plus3 = {
        (new_score_bcd[19:16] >= 5) ? new_score_bcd[19:16] + 4'd3 : new_score_bcd[19:16],
        (new_score_bcd[15:12] >= 5) ? new_score_bcd[15:12] + 4'd3 : new_score_bcd[15:12],
        (new_score_bcd[11:8]  >= 5) ? new_score_bcd[11:8]  + 4'd3 : new_score_bcd[11:8],
        (new_score_bcd[7:4]   >= 5) ? new_score_bcd[7:4]   + 4'd3 : new_score_bcd[7:4],
        (new_score_bcd[3:0]   >= 5) ? new_score_bcd[3:0]   + 4'd3 : new_score_bcd[3:0]
    };

    // writes the new line to text_ram, 1 character per clock
    logic [4:0] chars_left = 0;
    assign busy = (dabble_steps != 0) || (chars_left != 0);
    logic [2:0] write_row;
    wire [3:0] write_col = 4'(5'd16 - chars_left);

    // 5th place gets kicked off so the new score can use its line
    wire [2:0] freed_row = rank_text_row[4*3 +: 3];

    logic [6:0] write_char;
    always_comb begin
        write_char = SPACE;

        // name
        for (int c = 0; c < 8; c++)
            if (write_col == c + 2) write_char = new_name[c * 7 +: 7];

        // score, d = 0 is the ones digit. the shift checks for leading zeros so they stay blank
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

            // has to beat 5th place to get on
            if (new_score > rank_score[4*14 +: 14]) begin
                write_row <= freed_row;
                chars_left <= 16;

                // shift down every rank that got beat and put the new score in the gap
                for (int r = 4; r > 0; r--) begin
                    if (new_score > rank_score[r*14 +: 14]) begin
                        if (new_score > rank_score[(r-1)*14 +: 14]) begin
                            // beat the one above too, so that one moves down to here
                            rank_score[r*14 +: 14] <= rank_score[(r-1)*14 +: 14];
                            rank_text_row[r*3 +: 3] <= rank_text_row[(r-1)*3 +: 3];
                            rank_tag[r*2 +: 2] <= rank_tag[(r-1)*2 +: 2];
                        end else begin
                            // new score goes here
                            rank_score[r*14 +: 14] <= new_score;
                            rank_text_row[r*3 +: 3] <= freed_row;
                            rank_tag[r*2 +: 2] <= new_tag;
                        end
                    end
                end

                // 1st place is separate since there's no rank above it to check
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


    // drawing (works the same way as name_entry)

    // 16x16 letters drawn at 2x = 32x32 on screen
    // in the offsets, [9:5] = which letter and [4:1] = which pixel of the letter
    localparam int TITLE_X = 144;
    localparam int TITLE_Y = 48;
    localparam int LIST_X = 64;
    localparam int LIST_Y = 128;

    localparam logic [87:0] TITLE = "HIGH SCORES";      // first letter is in the TOP byte

    // offsets from the top left corners, underflows to something huge if we're left of/above it
    wire [9:0] title_x = column - 10'(TITLE_X);
    wire [9:0] title_y = row - 10'(TITLE_Y);
    wire [9:0] list_x = column - 10'(LIST_X);
    wire [9:0] list_y = row - 10'(LIST_Y);

    wire in_title = title_x < 11 * 32 && title_y < 32;
    // lines are 64 px apart but the text is only 32 tall, list_y[5] is the blank half
    wire in_list = list_x < 16 * 32 && list_y < 5 * 64 && !list_y[5];

    // look up the rank for this line of the screen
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

    // pipeline registers, the number at the end is the stage
    logic [6:0] text_char_1;
    logic [2:0] line_rank_1;
    logic [3:0] char_col_1;             // 0-15 across the line
    logic [3:0] glyph_row_1, glyph_col_1;
    logic in_title_1, in_list_1;
    logic [1:0] line_tag_1;

    logic [6:0] glyph_char_2;
    logic [5:0] ink_color_2;
    logic [3:0] glyph_row_2, glyph_col_2;

    logic [15:0] glyph_bits, glyph_bits_3;
    logic [3:0] glyph_col_3;
    logic [5:0] ink_color_3;

    assign font_ch = glyph_char_2;
    assign font_row = glyph_row_2;
    assign glyph_bits = font_bits;

    always_ff @(posedge clk) begin
        // stage 1: read text_ram
        text_char_1 <= text_ram[{line_text_row, list_x[8:5]}];
        line_rank_1 <= line_rank;
        char_col_1 <= in_title ? title_x[8:5] : list_x[8:5];
        glyph_row_1 <= in_title ? title_y[4:1] : list_y[4:1];
        glyph_col_1 <= in_title ? title_x[4:1] : list_x[4:1];
        in_title_1 <= in_title;
        in_list_1 <= in_list;
        line_tag_1 <= line_tag;

        // stage 2: pick the letter and its color
        if (in_title_1) glyph_char_2 <= TITLE[(4'd10 - char_col_1) * 8 +: 7];
        else if (in_list_1 && char_col_1 == 0) glyph_char_2 <= 7'd49 + line_rank_1;  // rank number, 49 is '1'
        else if (in_list_1) glyph_char_2 <= text_char_1;
        else glyph_char_2 <= SPACE;

        if (in_title_1) ink_color_2 <= TITLE_YELLOW;
        else if (line_tag_1 == 1) ink_color_2 <= PLAYER1_CYAN;
        else if (line_tag_1 == 2) ink_color_2 <= PLAYER2_ORANGE;
        else ink_color_2 <= WHITE;

        glyph_row_2 <= glyph_row_1;
        glyph_col_2 <= glyph_col_1;

        // stage 3: save the row from font_rom
        glyph_bits_3 <= glyph_bits;
        glyph_col_3 <= glyph_col_2;
        ink_color_3 <= ink_color_2;

        // stage 4: output. ~ because bit 15 is the left pixel
        rgb <= glyph_bits_3[~glyph_col_3] ? ink_color_3 : BLACK;
    end
endmodule
