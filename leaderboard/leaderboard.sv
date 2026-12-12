/* 
 * leaderboard.sv  
 * Written by: Jerry Qiao
 * Date started: Dec 10 2026
 * ES4 Final Project
 * Purpose: Display the relevant pixels for the leaderboard
 */
// uses 6bit char (0 -> 9 and a - z and ' ')

 module leaderboard (
    input logic clk, // each rising clock edge will produce a new pixel

    // player 1 data
    input logic [17:0] name1, // 3 x 6bit char (0 -> 9 and a - z and ' ')
    input int score1,

    // player2 data
    input logic [17:0] name2,
    input int score2,
    
    input logic gameState, // if this signal is high, leaderboard activates
                           // takes in p1 and p2 data on rising edge of gamestate
    input int pixelX, // 0 ~ 639 VGA monitor width
    input int pixelY, // 0 ~ 480 VGA monitor height

    output logic [5:0] rgb,
 );

    // our display only handles 40x30 monspaced chars
    // task: store, sort, display    
    
// 40 columns x 30 rows of 16x16 pixel character cells
    localparam int COLS = 40;
    localparam int ROWS = 30;
    localparam int TOP_N = 5;

    // a top 5 player entry, 3 char name and int score
    typedef struct packed {
        logic [17:0] name;
        int          score;
    } entry_t;

    entry_t top_board [0:TOP_N-1]; // stores top 5 players
    logic   gameState_q;

    // Convert 6-bit compact char code to 7-bit ASCII to send to font_rom
    function automatic logic [6:0] to_ascii(input logic [5:0] code);
        if (code <= 6'd9) begin
            to_ascii = 7'd48 + {1'b0, code};
        end else if (code >= 6'd10 && code <= 6'd35) begin
            to_ascii = 7'd97 + {1'b0, (code - 6'd10)};
        end else begin
            to_ascii = 7'd32; // ' '
        end
    endfunction

    // Insert a single (name, score) pair into a sorted descending array of TOP_N
    function automatic void insert_top5(
        input  entry_t board_in  [0:TOP_N-1],
        input  logic [17:0] new_name,
        input  int          new_score,
        output entry_t board_out [0:TOP_N-1]
    );
        int pos;
        pos = TOP_N;
        // see which rank the new score should be
        for (int i = TOP_N - 1; i >= 0; i--) begin
            if (new_score > board_in[i].score) begin
                pos = i;
            end
        end

        // if we find that the new score is higher than a ranked score
        if (pos < TOP_N) begin
            // init board out
            for (int i = 0; i < pos; i++) begin
                board_out[i] = board_in[i];
            end
            // insert
            board_out[pos].name  = new_name;
            board_out[pos].score = new_score;
            // put the shifted named back in
            for (int i = pos + 1; i < TOP_N; i++) begin
                board_out[i] = board_in[i - 1];
            end
        end else begin
            for (int i = 0; i < TOP_N; i++) begin
                board_out[i] = board_in[i];
            end
        end
    endfunction

    // Extract 4 decimal digits (0000..9999) as 6-bit digit codes
    function automatic void score_to_digits(
        input  int         val,
        output logic [5:0] d3,
        output logic [5:0] d2,
        output logic [5:0] d1,
        output logic [5:0] d0
    );
        int clamped; // limits max score
        if (val < 0) begin
            clamped = 0;
        end else if (val > 9999) begin
            clamped = 9999;
        end else begin
            clamped = val;
        end

        d3 = 6'((clamped / 1000) % 10);
        d2 = 6'((clamped / 100)  % 10);
        d1 = 6'((clamped / 10)   % 10);
        d0 = 6'(clamped % 10);
    endfunction

    // gameState_q declare in the first lines or so
    // Rising-edge detection and score table update
    always_ff @(posedge clk) begin
        entry_t after_p1 [0:TOP_N-1]; // top 5 after inserting p1
        entry_t after_p2 [0:TOP_N-1]; // top 5 after inserting p2

        gameState_q <= gameState;

        // updates the score on rising edge of gamestate
        if (gameState && !gameState_q) begin
            insert_top5(top_board, name1, score1, after_p1);
            insert_top5(after_p1,  name2, score2, after_p2);
            for (int i = 0; i < TOP_N; i++) begin
                top_board[i] <= after_p2[i];
            end
        end
    end

    // Character cell coordinates (each char is 16x16 pixels)
    logic [5:0] char_col; // 0 -> 39
    logic [4:0] char_row; // 0 -> 29
    // glyph is 16x16 grid for a single char
    logic [3:0] glyph_row; 
    logic [3:0] glyph_col;
    logic       in_bounds;


    always_comb begin
        // ensures requested pixel can be reasonably displayed. 
        in_bounds = (pixelX >= 0) && (pixelX < 640) && (pixelY >= 0) && (pixelY < 480);
        char_col  = in_bounds ? 6'(pixelX >> 4) : 6'd0;
        char_row  = in_bounds ? 5'(pixelY >> 4) : 5'd0;
        // 
        glyph_row = 4'(pixelY[3:0]);
        glyph_col = 4'(pixelX[3:0]);
    end

    // Map (char_row, char_col) to 7-bit ASCII character
    logic [6:0] rom_ch;

    // use the bitmap to set up and store what the leaderboard screen should look ike
    always_comb begin
        logic [5:0] s_d3, s_d2, s_d1, s_d0;
        int rank_idx;

        rom_ch = 7'd32; // default space
        s_d3   = 6'd0;
        s_d2   = 6'd0;
        s_d1   = 6'd0;
        s_d0   = 6'd0;
        rank_idx = 0;

        // Line 0: "leaderboard" (11 chars)
        if (char_row == 5'd0) begin
            case (char_col)
                6'd0:  rom_ch = 7'd108; // 'l'
                6'd1:  rom_ch = 7'd101; // 'e'
                6'd2:  rom_ch = 7'd97;  // 'a'
                6'd3:  rom_ch = 7'd100; // 'd'
                6'd4:  rom_ch = 7'd101; // 'e'
                6'd5:  rom_ch = 7'd114; // 'r'
                6'd6:  rom_ch = 7'd98;  // 'b'
                6'd7:  rom_ch = 7'd111; // 'o'
                6'd8:  rom_ch = 7'd97;  // 'a'
                6'd9:  rom_ch = 7'd114; // 'r'
                6'd10: rom_ch = 7'd100; // 'd'
                default: rom_ch = 7'd32;
            endcase
        end
        // Line 1: "Rank Name Score"
        else if (char_row == 5'd1) begin
            case (char_col)
                // "Rank" at cols 0..3
                6'd0: rom_ch = 7'd82;  // 'R'
                6'd1: rom_ch = 7'd97;  // 'a'
                6'd2: rom_ch = 7'd110; // 'n'
                6'd3: rom_ch = 7'd107; // 'k'
                // "Name" at cols 6..9
                6'd6: rom_ch = 7'd78;  // 'N'
                6'd7: rom_ch = 7'd97;  // 'a'
                6'd8: rom_ch = 7'd109; // 'm'
                6'd9: rom_ch = 7'd101; // 'e'
                // "Score" at cols 12..16
                6'd12: rom_ch = 7'd83;  // 'S'
                6'd13: rom_ch = 7'd99;  // 'c'
                6'd14: rom_ch = 7'd111; // 'o'
                6'd15: rom_ch = 7'd114; // 'r'
                6'd16: rom_ch = 7'd101; // 'e'
                default: rom_ch = 7'd32;
            endcase
        end
        // Lines 2..6: Top 5 entries (Rank 1..5)
        else if (char_row >= 5'd2 && char_row <= 5'd6) begin
            rank_idx = int'(char_row) - 2;
            score_to_digits(top_board[rank_idx].score, s_d3, s_d2, s_d1, s_d0);

            case (char_col)
                // Rank digit (1..5) at col 1
                6'd1:  rom_ch = 7'd49 + 7'(rank_idx); // '1'..'5'
                // 3-char player name at cols 6..8
                6'd6:  rom_ch = to_ascii(top_board[rank_idx].name[17:12]);
                6'd7:  rom_ch = to_ascii(top_board[rank_idx].name[11:6]);
                6'd8:  rom_ch = to_ascii(top_board[rank_idx].name[5:0]);
                // 4-digit score at cols 12..15
                6'd12: rom_ch = to_ascii(s_d3);
                6'd13: rom_ch = to_ascii(s_d2);
                6'd14: rom_ch = to_ascii(s_d1);
                6'd15: rom_ch = to_ascii(s_d0);
                default: rom_ch = 7'd32;
            endcase
        end
    end

    logic [15:0] glyph_bits;

    font_rom u_font_rom (
        .ch   (rom_ch),
        .row  (glyph_row),
        .bits (glyph_bits)
    );

    logic pixel_on;
    assign pixel_on = in_bounds && glyph_bits[4'(15 - glyph_col)];

    // Synchronous RGB output: 0 when gameState == 0, white text on black when active
    always_ff @(posedge clk) begin
        if (!gameState) begin
            rgb <= 6'b000000;
        end else if (pixel_on) begin
            rgb <= 6'b111111;
        end else begin
            rgb <= 6'b000000;
        end
    end

endmodule