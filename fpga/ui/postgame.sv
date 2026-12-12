// process higher score first, then check other score against the
// fifth place score, so that we can update the leaderboard accordingly

module postgame (
    input logic clk, reset, start, frameTick, name_screen_visible,

    input logic [13:0] final_score1, final_score2,

    input logic [7:0] buttons1, buttons2,

    input logic [9:0] column, row,
    
    output wire needs_name,
    output wire finished,

    output logic [5:0] name_rgb4 = 0,
    output wire [5:0] board_rgb4,
    
    output wire [6:0] font_ch,
    output wire [3:0] font_row,
    input wire [15:0] font_bits
);
    typedef enum logic [3:0] {
        IDLE,
        CHECK_SCORE,
        RELEASE_BUTTONS,
        EDIT_NAME,
        SUBMIT_SCORE,
        WAIT_INSERT,
        ADVANCE,
        DONE
    } phase_t;

    phase_t phase = IDLE;

    logic [13:0] saved_score1 = 0;
    logic [13:0] saved_score2 = 0;

    logic player = 0;
    logic second_player = 0;

    // says PLAYER 1 
    localparam logic [55:0] TITLE1 = {
        7'd49, 7'd32, 7'd82, 7'd69,
        7'd89, 7'd65, 7'd76, 7'd80
    };
    // or PLAYER 2
    localparam logic [55:0] TITLE2 = {
        7'd50, 7'd32, 7'd82, 7'd69,
        7'd89, 7'd65, 7'd76, 7'd80
    };

    wire [7:0] selected_buttons = player ? buttons2 : buttons1;
    wire [55:0] title = player ? TITLE2 : TITLE1;

    wire [13:0] candidate_score = player ? saved_score2 : saved_score1;

    wire [5:0] player_color = player ? 6'b11_10_00 : 6'b00_11_11;

    wire [55:0] entered_name;
    wire [3:0] entered_length;
    wire entry_done;
    wire [5:0] name_rgb3;

    wire [6:0] name_font_ch;
    wire [3:0] name_font_row;
    wire [6:0] board_font_ch;
    wire [3:0] board_font_row;

    wire [13:0] min_score;
    wire board_busy;

    wire entry_reset =
        reset || 
        phase == IDLE ||
        phase == CHECK_SCORE ||
        phase == RELEASE_BUTTONS;

    // stop editing name as soon as the start has been initiated
    // the name register holds the name until the leaderboard takes it
    // so we can save space without an extra 56 bit name register
    wire [7:0] entry_buttons = 
    name_screen_visible && phase == EDIT_NAME && !entry_done
        ? selected_buttons 
        : 8'd0;

    name_entry keyboard (
        .clk(clk),
        .reset(entry_reset),
        .buttons(entry_buttons),
        .column(column),
        .row(row),
        .title(title),
        .color(player_color),
        .name(entered_name),
        .len(entered_length),
        .done(entry_done),
        .rgb(name_rgb3),
        .font_ch(name_font_ch),
        .font_row(name_font_row),
        .font_bits(font_bits)
    );

    leaderboard scores (
        .clk(clk),
        .insert(!reset && phase == SUBMIT_SCORE && !board_busy),
        .name(entered_length == 0 ? title : entered_name),
        .score(candidate_score),
        .tag(player ? 2'd2 : 2'd1),
        .clear_tags(reset),
        .column(column),
        .row(row),
        .min_score(min_score),
        .rgb(board_rgb4),
        .busy(board_busy),
        .font_ch(board_font_ch),
        .font_row(board_font_row),
        .font_bits(font_bits)
    );

    assign font_ch = name_screen_visible ? name_font_ch : board_font_ch;

    assign font_row = name_screen_visible ? name_font_row : board_font_row;

    always_ff @(posedge clk) name_rgb4 <= name_rgb3;

    assign needs_name = 
        phase == RELEASE_BUTTONS ||
        phase == EDIT_NAME ||
        phase == SUBMIT_SCORE ||
        phase == WAIT_INSERT;

    assign finished = phase == DONE;

    always_ff @(posedge clk) begin
        if (reset) begin
            phase <= IDLE;
            saved_score1 <= 0;
            saved_score2 <= 0;
            player <= 0;
            second_player <= 0;
        end else begin
            case (phase)
                IDLE: begin
                    if (start) begin
                        saved_score1 <= final_score1;
                        saved_score2 <= final_score2;

                        player <= final_score2 > final_score1;
                        second_player <= 0;
                        phase <= CHECK_SCORE;
                    end
                end
                CHECK_SCORE: begin
                    if (!board_busy) begin
                        if (candidate_score > min_score)
                            phase <= RELEASE_BUTTONS;
                        else 
                            phase <= ADVANCE;
                    end
                end

                RELEASE_BUTTONS: begin
                    // held button from playing game wont type / submit
                    if (name_screen_visible && selected_buttons == 8'd0)
                        phase <= EDIT_NAME;
                end

                EDIT_NAME: begin
                    if (entry_done) begin
                        phase <= SUBMIT_SCORE;
                    end
                end

                SUBMIT_SCORE: begin
                    if (!board_busy)
                        phase <= WAIT_INSERT;
                end

                WAIT_INSERT: begin
                    if (!board_busy)
                        phase <= ADVANCE;
                end

                ADVANCE: begin
                    if (frameTick) begin
                        if (!second_player) begin
                            player <= !player;
                            second_player <= 1;
                            phase <= CHECK_SCORE;
                        end else begin
                            phase <= DONE;
                        end
                    end
                end

                DONE: begin
                    // do nothing and keep everything the same til next reset
                end

                default: phase <= IDLE;
            endcase
        end
    end
endmodule