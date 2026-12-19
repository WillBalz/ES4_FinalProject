module top (
    input logic clk,              // 12 MHz from board
    input logic controller_data,
    input logic controller_data2,

    output logic latch,
    output logic controller_clk,

    output logic signal,          
    output logic hsync,
    output logic vsync,
    output logic [1:0] red,
    output logic [1:0] green,
    output logic [1:0] blue
);
    logic pixel_clk;
    logic controller_system_clk;

    logic timing_hsync, timing_vsync;
    logic [1:0] scene_red, scene_green, scene_blue;

    logic [9:0] column, row;
    logic visible;
    logic [7:0] buttons1, buttons2;

    logic [1:0] r1, g1, b1, r2, g2, b2;
    logic on1, on2;

    logic [1:0] dr1, dg1, db1, dr2, dg2, db2;
    logic draw1_on, draw2_on;

    // flappy bird still owns its pipe-passing score
    // and the math component keeps a separate total
    // and then score1/score2 are the combined totals used to decide the winner
    wire [13:0] flappy_score1, flappy_score2;
    wire [13:0] math_score1, math_score2;
    wire [13:0] score1, score2;
    wire [15:0] total_bcd1, total_bcd2;

    logic [13:0] final_score1 = 14'd0;
    logic [13:0] final_score2 = 14'd0;

    typedef enum logic [1:0] {
        TIE = 2'd0,
        PLAYER1_WINS = 2'd1,
        PLAYER2_WINS = 2'd2
    } round_result_t;

    round_result_t round_result = TIE;

    logic scores_captured = 1'b0;
    logic result_valid = 1'b0;

    // the combined score is pipelined so we need to allow it to settle after
    // the final gameplay clock before freezing the results
    logic [1:0] result_wait = 2'd0;

    // all of this is obviously logic to deal with game states
    typedef enum logic [2:0] {
        LOBBY,
        COUNTDOWN,
        PLAYING,
        RESULTS,
        NAME_ENTRY,
        LEADERBOARD
    } game_state_t;

    game_state_t state = LOBBY;
    game_state_t next_state;

    wire system_reset;

    logic ready1 = 1'b0;
    logic ready2 = 1'b0;

    wire both_ready = ready1 && ready2;
    wire playing = (state == PLAYING);

    // "build" the first question during the countdown
    // scoring the math problems only happens during PLAYING
    wire math_enabled = (state == COUNTDOWN) || playing;

    logic [5:0] countdown_frames = 6'd0;
    logic [1:0] countdown_digit = 2'd3;

    // use frames as a measure of time
    // 60 frames per digit makes 3, 2, 1 take approx 3 sec
    logic frameTick = 1'b0;

    wire countdown_done =
        frameTick &&
        (countdown_frames == 6'd59) &&
        (countdown_digit == 2'd1);

    logic [5:0] round_frames = 6'd0;
    logic [7:0] round_seconds_bcd = 8'h60;

    wire round_done =
        frameTick &&
        (round_frames == 6'd59) &&
        (round_seconds_bcd == 8'h01);

    // one clock hit when the lobby starts a new round
    // resetting a round clears current scores and drawings but doesn't
    // erase the high-score table
    wire round_reset =
        !system_reset &&
        (state == LOBBY) &&
        (next_state == COUNTDOWN);

    // Signals returned by the postgame controller
    // it collects the names and inserts scores into the leaderboard
    wire postgame_needs_name;
    wire postgame_finished;
    logic postgame_started = 1'b0;

    // A press may arrive between frame boundaries
    // so we remember it until the next frameTick
    logic continue_pending = 1'b0;
    wire continue_requested;
    wire postgame_start;

    always_ff @(posedge pixel_clk) begin
        if (system_reset)
            state <= LOBBY;
        else
            state <= next_state;
    end

    always_comb begin
        // if nothing triggers we stay where we are
        next_state = state;

        case (state)
            LOBBY: begin
                // change screens only during vert blanking
                if (frameTick && both_ready)
                    next_state = COUNTDOWN;
            end

            COUNTDOWN: begin
                if (countdown_done)
                    next_state = PLAYING;
            end

            PLAYING: begin
                if (round_done)
                    next_state = RESULTS;
            end

            RESULTS: begin
                // stay on the results screen until A starts postgame
                if (frameTick && postgame_started) begin
                    if (postgame_finished)
                        next_state = LEADERBOARD;
                    else if (postgame_needs_name)
                        next_state = NAME_ENTRY;
                end
            end

            NAME_ENTRY: begin
                // postgame reuses one keyboard for both qualifying players
                // so we stay in this game state until both names are settled
                if (frameTick && postgame_finished)
                    next_state = LEADERBOARD;
            end

            LEADERBOARD: begin
                // Either player can press A to return to the lobby
                if (frameTick && continue_requested)
                    next_state = LOBBY;
            end

            default: next_state = LOBBY;
        endcase
    end

    always_ff @(posedge pixel_clk) begin
        if (system_reset || round_reset) begin
            countdown_frames <= 6'd0;
            countdown_digit <= 2'd3;
        end else if (state == COUNTDOWN && frameTick) begin
            if (countdown_frames == 6'd59) begin
                countdown_frames <= 6'd0;

                if (countdown_digit > 2'd1)
                    countdown_digit <= countdown_digit - 2'd1;
            end else begin
                countdown_frames <= countdown_frames + 6'd1;
            end
        end
    end

    always_ff @(posedge pixel_clk) begin
        if (system_reset || round_reset) begin
            round_frames <= 6'd0;
            round_seconds_bcd <= 8'h60;
        end else if (playing && frameTick) begin
            if (round_frames == 6'd59) begin
                round_frames <= 6'd0;

                // subtract one from the two decimal digits
                // so like 50 becomes 49 rather than hex 4F.
                if (round_seconds_bcd != 8'h00) begin
                    if (round_seconds_bcd[3:0] != 4'd0) begin
                        round_seconds_bcd[3:0] <=
                            round_seconds_bcd[3:0] - 4'd1;
                    end else begin
                        round_seconds_bcd[3:0] <= 4'd9;
                        round_seconds_bcd[7:4] <=
                            round_seconds_bcd[7:4] - 4'd1;
                    end
                end
            end else begin
                round_frames <= round_frames + 6'd1;
            end
        end
    end

    always_ff @(posedge pixel_clk) begin
        if (system_reset || round_reset) begin
            final_score1 <= 14'd0;
            final_score2 <= 14'd0;

            scores_captured <= 1'b0;
            result_valid <= 1'b0;
            result_wait <= 2'd0;
            round_result <= TIE;
        end else if (state == RESULTS) begin
            if (!scores_captured) begin
                // A pipe can still give out a point  on the clock tick that
                // changes PLAYING to RESULTS. and wait for player_total
                // to include that update before taking the snapshot of the score
                if (result_wait != 2'd2) begin
                    result_wait <= result_wait + 1'b1;
                end else begin
                    final_score1 <= score1;
                    final_score2 <= score2;
                    scores_captured <= 1'b1;
                end
            end else if (!result_valid) begin
                // these are frozen values, so later UI interactions can't
                // change who won the round
                if (final_score1 > final_score2)
                    round_result <= PLAYER1_WINS;
                else if (final_score2 > final_score1)
                    round_result <= PLAYER2_WINS;
                else
                    round_result <= TIE;

                result_valid <= 1'b1;
            end
        end
    end

    // from lab 7
    mypll pll (
        .clock_in(clk),
        .clock_out(signal),
        .global_clk(pixel_clk),
        .locked()
    );

    // keeping with the 48 MHz base clock
    SB_HFOSC #(
        .CLKHF_DIV("0b00")
    ) controller_osc (
        .CLKHFPU(1'b1),
        .CLKHFEN(1'b1),
        .CLKHF(controller_system_clk)
    );

    controller_pair controllers (
        .clk(controller_system_clk),
        .data1(controller_data),
        .data2(controller_data2),
        .latch(latch),
        .controller_clk(controller_clk),
        .buttons1(buttons1),
        .buttons2(buttons2)
    );

    //also from lab 7
    vga display_timing (
        .pixel_clk(pixel_clk),
        .column(column),
        .row(row),
        .hsync(timing_hsync),
        .vsync(timing_vsync),
        .visible(visible)
    );

    // each bit is independent and represents a held button
    // we're synchronizing the whole bit string of inputs
    // pixel as in synchronized with pixel clk
    //
    // Actual controller byte:
    // [7] A, [6] B, [5] Select, [4] Start,
    // [3] Up, [2] Down, [1] Left, [0] Right.
    logic [7:0] buttons1_meta = 0, buttons1_pixel = 0;
    logic [7:0] buttons2_meta = 0, buttons2_pixel = 0;

    // bit 0 is for p1 and bit 1 is for p2
    wire [1:0] a_down = {
        buttons2_pixel[7],
        buttons1_pixel[7]
    };

    logic [1:0] a_previous = 2'b00;

    // a_pressed is a 1 tick pulse
    // when a button is held ofc, current=1 and previous=1, so it doesn't repeat
    wire [1:0] a_pressed = a_down & ~a_previous;

    wire [1:0] start_down = {
        buttons2_pixel[4],
        buttons1_pixel[4]
    };

    logic [1:0] start_previous = 2'b00;
    wire [1:0] start_pressed = start_down & ~start_previous;

    always_ff @(posedge pixel_clk) start_previous <= start_down;

    always_ff @(posedge pixel_clk) begin
        // always tracking button history
        a_previous <= a_down;

        if (system_reset || state != LOBBY) begin
            ready1 <= 1'b0;
            ready2 <= 1'b0;
        end else begin
            if (a_pressed[0]) ready1 <= 1'b1;
            if (a_pressed[1]) ready2 <= 1'b1;
        end
    end

    // synchronizes control inputs to pixel clk
    always_ff @(posedge pixel_clk) begin
        buttons1_meta <= buttons1;
        buttons1_pixel <= buttons1_meta;

        buttons2_meta <= buttons2;
        buttons2_pixel <= buttons2_meta;
    end

    // frameTick was combinational which made sense,
    // but the critical path was too long
    // pipeline
    always_ff @(posedge pixel_clk) begin
        frameTick <= (column == 10'd0 && row == 10'd480);
    end

    // both players have to hit start to reset the match
    wire reset_down = buttons1_pixel[4] && buttons2_pixel[4];

    logic reset_previous = 0;
    logic reset_pending = 1'b1;

    // the start button is also used for submitting a name that you entered 
    // so we need to be able to track when you're actually allowed to 
    wire reset_allowed =
        state == LOBBY || state == COUNTDOWN || state == PLAYING;

    wire reset_edge =
        reset_allowed && reset_down && !reset_previous;

    // shared reset pulse for both of the games
    // registered for pipelining
    logic match_reset = 1'b0;

    always_ff @(posedge pixel_clk) begin
        match_reset <= frameTick && (reset_pending || reset_edge);
    end

    assign system_reset = match_reset;

    // remember a reset request until vertical blanking period
    // holding start causes one reset rather than continuous
    always_ff @(posedge pixel_clk) begin
        reset_previous <= reset_down;

        if (frameTick)
            reset_pending <= 0;
        else if (reset_edge)
            reset_pending <= 1;
    end

    assign continue_requested = continue_pending || (|start_pressed);

    always_ff @(posedge pixel_clk) begin
        if (system_reset ||
            (state != RESULTS && state != LEADERBOARD)) begin
            continue_pending <= 0;
        end else if (frameTick) begin
            continue_pending <= 0;
        end else if (|start_pressed) begin
            continue_pending <= 1;
        end
    end

    assign postgame_start =
        !system_reset &&
        state == RESULTS &&
        result_valid &&
        !postgame_started &&
        frameTick &&
        continue_requested;

    always_ff @(posedge pixel_clk) begin
        if (system_reset || round_reset)
            postgame_started <= 0;
        else if (postgame_start)
            postgame_started <= 1;
    end

    // Combine the two score sources once per player
    // the binary total is for comparisons and BCD is for screen digits
    player_total player1_total (
        .clk(pixel_clk),
        .reset(system_reset || round_reset),
        .frameTick(frameTick),
        .flappy_score(flappy_score1),
        .math_score(math_score1),
        .total(score1),
        .score_bcd(total_bcd1)
    );

    player_total player2_total (
        .clk(pixel_clk),
        .reset(system_reset || round_reset),
        .frameTick(frameTick),
        .flappy_score(flappy_score2),
        .math_score(math_score2),
        .total(score2),
        .score_bcd(total_bcd2)
    );

    // make instance of flappybird_render for the game
    flappybird_render #(
        .BIRD_BODY_COLOR(6'b00_00_11),
        .BIRD_WING_COLOR(6'b00_10_10)
    ) left_game (
        .pixel_clk(pixel_clk),
        .frameTick(frameTick),
        .jumpIn(buttons1_pixel[7]),
        .match_reset(match_reset),
        .round_reset(round_reset),
        .playing(playing),

        // show the combined score, but still return the Flappy-only
        // binary score through the score output
        .total_score_bcd(total_bcd1),

        .column(column),
        .row(row),
        .x_center(10'd158),
        .y_center(10'd120),
        .visible(visible),

        .game_on(on1),
        .red(r1),
        .green(g1),
        .blue(b1),
        .score(flappy_score1)
    );

    flappybird_render #(
        .BIRD_BODY_COLOR(6'b11_10_00),
        .BIRD_WING_COLOR(6'b10_01_00)
    ) right_game (
        .pixel_clk(pixel_clk),
        .frameTick(frameTick),
        .jumpIn(buttons2_pixel[7]),
        .match_reset(match_reset),
        .round_reset(round_reset),
        .playing(playing),
        .total_score_bcd(total_bcd2),

        .column(column),
        .row(row),
        .visible(visible),
        .x_center(10'd482),
        .y_center(10'd120),

        .game_on(on2),
        .red(r2),
        .green(g2),
        .blue(b2),
        .score(flappy_score2)
    );

    wire math_ready;
    wire math_clear;
    wire math_panel_q;
    wire [5:0] math_rgb_q;

    wire [6:0] math_font_ch;
    wire [3:0] math_font_row;
    wire [15:0] shared_font_bits;

    // don't let players draw against a question that is still loading
    logic math_ready_q = 0;
    always_ff @(posedge pixel_clk) begin
        if (system_reset || round_reset) math_ready_q <= 0;
        else math_ready_q <= math_ready;
    end
    wire drawing_enabled = playing && math_ready_q;

    // the fifth bit is the select button which we are going to wire
    // to resetting current drawing pad
    wire [1:0] select_down = {
        buttons2_pixel[5],
        buttons1_pixel[5]
    };

    logic [1:0] select_previous = 2'b00;
    logic [1:0] clear_pending = 2'b00;

    wire [1:0] select_pressed = select_down & ~select_previous;

    // Manual clearing affects only the requesting player's pad.
    wire [1:0] user_clear =
        {2{frameTick && drawing_enabled}} &
        (clear_pending | select_pressed);

    // a new question clears both drawing pads
    // replicating {2{math_clear}} makes one pulse into two a two-bit "mask"
    // which is essentially a different representation of the same info but more useful for proceeding calcs
    wire [1:0] clear_draw = user_clear | {2{math_clear}};

    always_ff @(posedge pixel_clk) begin
        select_previous <= select_down;

        if (system_reset || round_reset ||
            !drawing_enabled || frameTick)
            clear_pending <= 2'b00;
        else
            clear_pending <= clear_pending | select_pressed;
    end

    // memory and recognizer connections for the two drawing panels
    wire inference1, inference2;
    wire image_ready1, image_ready2;
    wire image_edited1, image_edited2;
    wire image_pixel1, image_pixel2;

    // there is only one classifier address because
    // one drawing is classified at a time
    wire [9:0] inference_addr;

    // each player keeps his own prediction
    // even tho arithmetic hardware is common
    wire [3:0] prediction1, prediction2;
    wire prediction_valid1, prediction_valid2;

    drawing_recognizer recognizer (
        .clk(pixel_clk),

        // math_ready drops immediately after a correct answer.
        // we reset here here to cancel any remaining job for the old question
        // so its eventual result doesn't try to count for the new incoming question
        .reset(match_reset || round_reset || !playing || !math_ready),
        .frameTick(frameTick),

        .edited1(image_edited1),
        .edited2(image_edited2),
        .ready1(image_ready1),
        .ready2(image_ready2),

        .read_active1(inference1),
        .read_active2(inference2),
        .read_addr(inference_addr),

        .guess1(prediction1),
        .guess2(prediction2),
        .valid1(prediction_valid1),
        .valid2(prediction_valid2),

        .pixel1(image_pixel1),
        .pixel2(image_pixel2),
        .clear1(clear_draw[0]),
        .clear2(clear_draw[1])
    );

    math_round math_game (
        .clk(pixel_clk),
        .reset(system_reset || round_reset),
        .enabled(math_enabled),

        //  the cutoff is explicit that a newly recognized answer on
        // the clock that ends the round doesn't count for pts
        .accept_answers(playing && !round_done),
        .frameTick(frameTick),

        .column(column),
        .row(row),

        .prediction1(prediction1),
        .prediction2(prediction2),
        .valid1(prediction_valid1),
        .valid2(prediction_valid2),
        .edited1(image_edited1),
        .edited2(image_edited2),
        .clear1(user_clear[0]),
        .clear2(user_clear[1]),

        .bonus1(math_score1),
        .bonus2(math_score2),
        .question_ready(math_ready),
        .clear_drawings(math_clear),

        .panel_on(math_panel_q),
        .rgb(math_rgb_q),

        .font_ch(math_font_ch),
        .font_row(math_font_row),
        .font_bits(shared_font_bits)
    );

    draw_render #(
        .DRAW_WIDTH(225),
        .CELL_SIZE(8),

        // predictions are below the equation in the central gap
        .PREDICTION_X(136),
        .PREDICTION_Y(64)
    ) left_draw (
        .pixel_clk(pixel_clk),
        .frameTick(frameTick),
        .match_reset(match_reset || round_reset || clear_draw[0]),
        .playing(drawing_enabled),

        .column(column),
        .row(row),
        .visible(visible),

        .x_center(10'd120),
        .y_center(10'd360),

        .up(buttons1_pixel[3]),
        .down(buttons1_pixel[2]),
        .left(buttons1_pixel[1]),
        .right(buttons1_pixel[0]),
        .click(buttons1_pixel[6]),

        // ram ownership and returned pixel for recognition
        // pixel by pixel (not all fed at once)
        .inference_active(inference1),
        .inference_addr(inference_addr),
        .inference_pixel(image_pixel1),

        // drawing / clearing status for the "scheduler"
        // in drawing_recognizer
        .image_ready(image_ready1),
        .image_edited(image_edited1),

        // result shown in this panel
        .prediction(prediction1),
        .prediction_valid(prediction_valid1),

        .cursor_on(),
        .draw_on(draw1_on),
        .red(dr1),
        .green(dg1),
        .blue(db1)
    );

    draw_render #(
        .DRAW_WIDTH(225),
        .CELL_SIZE(8),
        .PREDICTION_X(-148),
        .PREDICTION_Y(64)
    ) right_draw (
        .pixel_clk(pixel_clk),
        .frameTick(frameTick),
        .match_reset(system_reset || round_reset || clear_draw[1]),
        .playing(drawing_enabled),

        .column(column),
        .row(row),
        .visible(visible),

        .x_center(10'd520),
        .y_center(10'd360),

        .up(buttons2_pixel[3]),
        .down(buttons2_pixel[2]),
        .left(buttons2_pixel[1]),
        .right(buttons2_pixel[0]),
        .click(buttons2_pixel[6]),

        .inference_active(inference2),
        .inference_addr(inference_addr),
        .inference_pixel(image_pixel2),

        .image_ready(image_ready2),
        .image_edited(image_edited2),

        .prediction(prediction2),
        .prediction_valid(prediction_valid2),

        .cursor_on(),
        .draw_on(draw2_on),
        .red(dr2),
        .green(dg2),
        .blue(db2)
    );

    wire [5:0] name_rgb4;
    wire [5:0] board_rgb4;

    wire [6:0] postgame_font_ch;
    wire [3:0] postgame_font_row;

    postgame postgame_ui (
        .clk(pixel_clk),
        .reset(system_reset || round_reset),
        .start(postgame_start),
        .frameTick(frameTick),
        .name_screen_visible(showing_name_entry),

        .final_score1(final_score1),
        .final_score2(final_score2),

        .buttons1(buttons1_pixel),
        .buttons2(buttons2_pixel),

        .column(column),
        .row(row),

        .needs_name(postgame_needs_name),
        .finished(postgame_finished),

        .name_rgb4(name_rgb4),
        .board_rgb4(board_rgb4),

        .font_ch(postgame_font_ch),
        .font_row(postgame_font_row),
        .font_bits(shared_font_bits)
    );

    // one instance of the font is used for everything
    // the math part needs it while constructing the questions,
    // the name entry and leaderboard need it while their screen is visible, and
    // the screen changes happen in blanking, which gives the pipelines time to catch up
    logic showing_postgame = 0;
    logic showing_name_entry = 0;

    always_ff @(posedge pixel_clk) begin
        if (system_reset) begin
            showing_postgame <= 0;
            showing_name_entry <= 0;
        end else begin
            showing_postgame <= next_state == NAME_ENTRY || next_state == LEADERBOARD;
            showing_name_entry <= next_state == NAME_ENTRY;
        end
    end
    

    font_rom shared_font (
        .ch(showing_postgame ? postgame_font_ch : math_font_ch),
        .row(showing_postgame ? postgame_font_row : math_font_row),
        .bits(shared_font_bits)
    );

    // the drawing outputs have one clock of latency at this point because
    // we delayed the ram by one clock tick
    // so we have to delay everything else right now
    // before putting it all together
    logic visible_q, divider_q;
    wire on1_q, on2_q;
    logic hsync_q, vsync_q;
    wire [5:0] game1_rgb_q, game2_rgb_q;

    logic [5:0] lobby_rgb_q;
    wire lobby_ready1_ink_q;
    wire lobby_ready2_ink_q;
    logic [1:0] lobby_ready_q;

    // the state travels with the pixel, as do visibility and RGB
    game_state_t state_q = LOBBY;
    game_state_t state_q2 = LOBBY;
    game_state_t state_q3 = LOBBY;
    game_state_t state_q4 = LOBBY;

    result_banner #(
        .WIN_TEXT({"    ", "READY", "    "}),
        .TEXT_X(4),
        .TEXT_Y(224)
    ) left_ready_label (
        .pixel_clk(pixel_clk),
        .column(column),
        .row(row),
        .winner(2'd1),
        .panel_on(),
        .ink_on(lobby_ready1_ink_q)
    );

    result_banner #(
        .WIN_TEXT({"    ", "READY", "    "}),
        .TEXT_X(324),
        .TEXT_Y(224)
    ) right_ready_label (
        .pixel_clk(pixel_clk),
        .column(column),
        .row(row),
        .winner(2'd1),
        .panel_on(),
        .ink_on(lobby_ready2_ink_q)
    );

    wire countdown_ink;
    logic countdown_ink_q;

    // dividing screen coords by 8 to make font big
    // we can use a score sprite just a little differently
    score_sprite #(
        .DIGITS(1),
        .X(37),
        .Y(25)
    ) countdown_display (
        .column({3'b000, column[9:3]}),
        .row({3'b000, row[9:3]}),
        .score_bcd({2'b00, countdown_digit}),
        .panel_on(),
        .ink_on(countdown_ink),
        .digit_ink_out(),
        .decimal_ink_out()
    );

    wire result_panel_q;
    wire result_text_ink_q;
    logic [5:0] result_rgb_q;
    logic result_valid_q = 0;

    result_banner winner_banner (
        .pixel_clk(pixel_clk),
        .column(column),
        .row(row),
        .winner(round_result),
        .panel_on(result_panel_q),
        .ink_on(result_text_ink_q)
    );

    always_ff @(posedge pixel_clk) begin
        countdown_ink_q <= countdown_ink;
        result_valid_q <= result_valid;

        case (round_result)
            PLAYER1_WINS: result_rgb_q <= 6'b00_11_11;
            PLAYER2_WINS: result_rgb_q <= 6'b11_10_00;
            default: result_rgb_q <= 6'b11_11_11;
        endcase
    end

    wire timer_panel;
    wire [1:0] timer_digit_ink;

    logic timer_panel_q;
    logic [1:0] timer_digit_ink_q;
    wire timer_ink_q;

    // another cheeky use of score_sprite
    score_sprite #(
        .DIGITS(2),
        .X(72),
        .Y(64)
    ) round_timer_display (
        // bigger, per prof. Donato's suggestion
        .column({2'b00, column[9:2]}),
        .row({2'b00, row[9:2]}),
        .score_bcd(round_seconds_bcd),
        .panel_on(timer_panel),
        .ink_on(),
        .digit_ink_out(timer_digit_ink),
        .decimal_ink_out()
    );

    // this is an optimization effort because we can
    // grab each digit of the timer, register them, and then OR them together
    // combinationally to display the timer
    always_ff @(posedge pixel_clk) begin
        timer_panel_q <= timer_panel;
        timer_digit_ink_q <= timer_digit_ink;
    end

    assign timer_ink_q = |timer_digit_ink_q;

    always_ff @(posedge pixel_clk) begin
        lobby_ready_q <= {ready2, ready1};

        if (column < 10'd320)
            lobby_rgb_q <= ready1 ? 6'b00_11_11 : 6'b00_01_01;
        else
            lobby_rgb_q <= ready2 ? 6'b11_10_00 : 6'b01_01_00;
    end

    // delayed these inside flappybird_render already
    assign on1_q = on1;
    assign on2_q = on2;

    assign game1_rgb_q = {r1, g1, b1};
    assign game2_rgb_q = {r2, g2, b2};

    always_ff @(posedge pixel_clk) begin
        visible_q <= visible;

        divider_q <=
            row < 240 &&
            column >= 316 &&
            column < 324;

        hsync_q <= timing_hsync;
        vsync_q <= timing_vsync;

        state_q <= state;
        state_q2 <= state_q;
        state_q3 <= state_q2;
        state_q4 <= state_q3;
    end

    always_comb begin
        {scene_red, scene_green, scene_blue} = 6'b00_00_00;

        if (visible_q) begin
            case (state_q)
                LOBBY: begin
                    {scene_red, scene_green, scene_blue} = lobby_rgb_q;

                    if ((lobby_ready_q[0] && lobby_ready1_ink_q) ||
                        (lobby_ready_q[1] && lobby_ready2_ink_q)) begin
                        {scene_red, scene_green, scene_blue} = 6'b00_00_00;
                    end
                end 

                COUNTDOWN: begin
                    {scene_red, scene_green, scene_blue} =
                        countdown_ink_q ? 6'b11_11_11 : 6'b00_00_00;
                end 

                PLAYING, RESULTS: begin
                    if (on1_q) begin
                        {scene_red, scene_green, scene_blue} = game1_rgb_q;
                    end else if (on2_q) begin
                        {scene_red, scene_green, scene_blue} = game2_rgb_q;
                    end else if (divider_q) begin
                        {scene_red, scene_green, scene_blue} = 6'b11_11_11;
                    end else if (draw1_on) begin
                        {scene_red, scene_green, scene_blue} = {dr1, dg1, db1};
                    end else if (draw2_on) begin
                        {scene_red, scene_green, scene_blue} = {dr2, dg2, db2};
                    end

                    // math eqns occupy the gap between the drawing grids
                    if (math_panel_q) begin
                        {scene_red, scene_green, scene_blue} = math_rgb_q;
                    end

                    if (state_q == PLAYING) begin
                        if (timer_panel_q) begin
                            {scene_red, scene_green, scene_blue} = 6'b00_00_00;
                        end

                        if (timer_ink_q) begin
                            if (round_seconds_bcd < 8'h10) begin
                                {scene_red, scene_green, scene_blue} = 6'b11_00_00;
                            end
                            else {scene_red, scene_green, scene_blue} = 6'b11_11_11;
                        end
                    end

                    if (state_q == RESULTS &&
                        result_valid_q && result_panel_q) begin
                        {scene_red, scene_green, scene_blue} =
                            result_text_ink_q ? result_rgb_q : 6'b00_00_00;
                    end
                end 

                default: begin
                    // fullscreen postgame pixels later
                    {scene_red, scene_green, scene_blue} = 6'b00_00_00;
                end
            endcase
        end 
    end 

    // the gameplay pixels are currently one clock old,
    // and 3 more registers make it four clocks old to match the leaderboard.
    // name_entry is three clocks old, and postgame adds the fourth tick of delay
    // The final output register adds one more clock to EVERY path
    // including sync and visibility
    logic [5:0] scene_rgb2 = 0;
    logic [5:0] scene_rgb3 = 0;
    logic [5:0] scene_rgb4 = 0;

    logic [2:0] hsync_align = 3'b111;
    logic [2:0] vsync_align = 3'b111;
    logic [2:0] visible_align = 0;

    always_ff @(posedge pixel_clk) begin
        scene_rgb2 <= {scene_red, scene_green, scene_blue};
        scene_rgb3 <= scene_rgb2;
        scene_rgb4 <= scene_rgb3;

        hsync_align <= {hsync_align[1:0], hsync_q};
        vsync_align <= {vsync_align[1:0], vsync_q};
        visible_align <= {visible_align[1:0], visible_q};

        hsync <= hsync_align[2];
        vsync <= vsync_align[2];

        // Always force black during blanking, regardless of which
        // renderer happens to produce nonzero pixels offscreen.
        if (!visible_align[2]) begin
            {red, green, blue} <= 6'b00_00_00;
        end else begin
            case (state_q4)
                NAME_ENTRY: {red, green, blue} <= name_rgb4;
                LEADERBOARD: {red, green, blue} <= board_rgb4;
                default: {red, green, blue} <= scene_rgb4;
            endcase
        end
    end
endmodule