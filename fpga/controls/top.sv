module top (
    input logic clk,              // 12 MHz from board
    input logic controller_data,
    input logic controller_data2,

    output logic latch,
    output logic controller_clk,

    output logic signal,          // PLL clock debug output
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

    logic [13:0] score1, score2; // remember for when implementing the FULL game logic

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

    // all of this is obviously logic to deal with game states
    typedef enum logic [2:0] {
            LOBBY,
            COUNTDOWN,
            PLAYING,
            RESULTS,
            LEADERBOARD
    } game_state_t;

    
    game_state_t state = LOBBY;
    game_state_t next_state;

    wire system_reset;

    logic ready1 = 1'b0;
    logic ready2 = 1'b0;

    wire both_ready = ready1 && ready2;
    wire playing = (state == PLAYING);

    logic [5:0] countdown_frames = 6'd0;
    logic [1:0] countdown_digit = 2'd3;

    // use frames as a measure of time so countdown from 3 2 1 takes about 1.5 sec
    wire countdown_done = frameTick && (countdown_frames == 6'd59) && (countdown_digit == 2'd1);

    logic [5:0] round_frames = 6'd0;

    logic [7:0] round_seconds_bcd = 8'h60;

    wire round_done = frameTick && (round_frames == 6'd59) && (round_seconds_bcd == 8'h01);

    // temp:
    wire round_reset = !system_reset && 
                    (state == LOBBY) && 
                    (next_state == COUNTDOWN);
    
    always_ff @(posedge pixel_clk) begin
        if (system_reset) state <= LOBBY;
        else state <= next_state;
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

            COUNTDOWN: 
                if (countdown_done)
                    next_state = PLAYING;

            PLAYING: begin
                if (round_done) 
                    next_state = RESULTS;
            end
            
            RESULTS: begin
                next_state = RESULTS;
            end

            default: begin
                next_state = LOBBY;
            end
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

                if (round_seconds_bcd != 8'h00) begin
                    if (round_seconds_bcd[3:0] != 4'd0) begin
                        round_seconds_bcd[3:0] <= round_seconds_bcd[3:0] - 4'd1;
                    end else begin
                        round_seconds_bcd[3:0] <= 4'd9;
                        round_seconds_bcd[7:4] <= round_seconds_bcd[7:4] - 4'd1;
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
            round_result <= TIE;
        end else if (state == RESULTS) begin
            if (!scores_captured) begin
                final_score1 <= score1;
                final_score2 <= score2;
                scores_captured <= 1'b1;
            end else if (!result_valid) begin
                if (final_score1 > final_score2) round_result <= PLAYER1_WINS;
                else if (final_score2 > final_score1) round_result <= PLAYER2_WINS;
                else round_result <= TIE;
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
    
    //each bit is independent and represents a held button 
    // so like [0] represents player 1 A
    // [1] --> player 2 A
    // [2] --> player 1 start
    // [3] --> player 2 start
    // we're now editing this to synchronize the whole bit string of inputs
    // pixel as in synchronized with pixel clk
    logic [7:0] buttons1_meta = 0, buttons1_pixel = 0;
    logic [7:0] buttons2_meta = 0, buttons2_pixel = 0;

    // bit 0 is for p1 and bit 1 is for p2
    wire [1:0] a_down = {
        buttons2_pixel[7],
        buttons1_pixel[7]
    };

    logic [1:0] a_previous = 2'b00;

    // a_pressed is a 1 tick pulse
    wire [1:0] a_pressed = a_down & ~a_previous;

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

    // frameTick was combinational which made sense, but the critical path was too long
    logic frameTick = 1'b0;
    // pipeline
    always_ff @(posedge pixel_clk) begin
        frameTick <= (column == 10'd0 && row == 10'd480);
    end
    // both players have to hit start to reset the match
    wire reset_down = buttons1_pixel[4] && buttons2_pixel[4];

    logic reset_previous = 0;
    logic reset_pending = 1'b1;

    wire reset_edge = reset_down && !reset_previous;

    // shared reset pulse for both of the games
    // registered for pipelining
    logic match_reset = 1'b0;

    always_ff @(posedge pixel_clk) begin
        match_reset <= frameTick && (reset_pending || reset_edge);
    end
    assign system_reset = match_reset;

    //remember a reset request until vertical blanking period
    //holding start causes one reset rather than continuous
    always_ff @(posedge pixel_clk) begin
        reset_previous <= reset_down;

        if (frameTick) reset_pending <= 0;
        else if (reset_edge) reset_pending <= 1;
    end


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

        .column(column),
        .row(row),
        .x_center(10'd158),
        .y_center(10'd120),
        .visible(visible),

        .game_on(on1),
        .red(r1),
        .green(g1),
        .blue(b1),
        .score(score1)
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

        .column(column),
        .row(row),
        .visible(visible),
        .x_center(10'd482),
        .y_center(10'd120),

        .game_on(on2),
        .red(r2),
        .green(g2),
        .blue(b2),
        .score(score2)
    );
    
    // the fifth bit is the select button which we are going to wire to resetting current drawing pad
    wire [1:0] select_down = {
        buttons2_pixel[5],
        buttons1_pixel[5]
    };

    logic [1:0] select_previous = 2'b00;
    logic [1:0] clear_pending = 2'b00;

    wire [1:0] select_pressed = select_down & ~select_previous;

    wire [1:0] clear_draw = {2{frameTick && playing}} & (clear_pending | select_pressed);

    always_ff @(posedge pixel_clk) begin
        select_previous <= select_down;

        if (system_reset || round_reset || !playing || frameTick) clear_pending <= 2'b00;
        else clear_pending <= clear_pending | select_pressed;
    end

        // memory and recognizer connections for the two drawing panels
    wire inference1, inference2;
    wire image_ready1, image_ready2;
    wire image_edited1, image_edited2;
    wire image_pixel1, image_pixel2;

    // there is only one classifier address because one drawing is classified at a time
    wire [9:0] inference_addr;

    // each player keeps his own prediction even tho arithmetic hardware is common
    wire [3:0] prediction1, prediction2;
    wire prediction_valid1, prediction_valid2;

    drawing_recognizer recognizer1 (
        .clk(pixel_clk),
        .reset(match_reset || round_reset || !playing),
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

    draw_render # (
        .CELL_SIZE(8)
        ) left_draw (
        .pixel_clk(pixel_clk),
        .frameTick(frameTick),
        .match_reset(match_reset || round_reset || clear_draw[0]),
        .playing(playing),
        
        .column(column),
        .row(row),
        .visible(visible),

        .x_center(10'd158),
        .y_center(10'd360),

        .up(buttons1_pixel[3]),
        .down(buttons1_pixel[2]),
        .left(buttons1_pixel[1]),
        .right(buttons1_pixel[0]),
        .click(buttons1_pixel[6]),

        // ram ownership and returned pixel for recognition pixel by pixel (not all fed at once)
        .inference_active(inference1),
        .inference_addr(inference_addr),
        .inference_pixel(image_pixel1),

        //drawing / clearing status for the "scheduler" in drawing_recognizer
        .image_ready(image_ready1),
        .image_edited(image_edited1),

        //result shown in this panel

        .prediction(prediction1),
        .prediction_valid(prediction_valid1),

        .cursor_on(),
        .draw_on(draw1_on),
        .red(dr1),
        .green(dg1),
        .blue(db1)
    );

    draw_render # (
        .CELL_SIZE(8)
        ) right_draw (
        .pixel_clk(pixel_clk),
        .frameTick(frameTick),
        .match_reset(system_reset || round_reset || clear_draw[1]),
        .playing(playing),
        
        .column(column),
        .row(row),
        .visible(visible),

        .x_center(10'd482),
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

    // the drawing outputs have one clock of latency because we delayed the ram by one clock tick
    // so we have to delay everything else right now before putting it all together
    logic visible_q, on1_q, on2_q, divider_q;
    logic hsync_q, vsync_q;
    logic [5:0] game1_rgb_q, game2_rgb_q;

    logic [5:0] lobby_rgb_q;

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
        .ink_on(countdown_ink)
    );

    wire result_panel_q;
    wire result_text_ink_q;
    logic [5:0] result_rgb_q;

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

        case (round_result)
            PLAYER1_WINS: result_rgb_q <= 6'b00_11_11;
            PLAYER2_WINS: result_rgb_q <= 6'b11_10_00;
            default: result_rgb_q <= 6'b11_11_11;
        endcase
    end

    wire timer_panel, timer_ink;
    logic timer_panel_q, timer_ink_q;

    // anther cheeky use of score_sprite
    score_sprite #(
        .DIGITS(2),
        .X(312),
        .Y(250)
    ) round_timer_display (
        .column(column),
        .row(row),
        .score_bcd(round_seconds_bcd),
        .panel_on(timer_panel),
        .ink_on(timer_ink)
    );

    always_ff @(posedge pixel_clk) begin
        timer_panel_q <= timer_panel;
        timer_ink_q <= timer_ink;
    end

    // temp lobby graphics
    always_ff @(posedge pixel_clk) begin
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
    end
    
    always_comb begin
        {scene_red, scene_green, scene_blue} = 6'b00_00_00;

        if (visible_q) begin
            if (state == LOBBY) {scene_red, scene_green, scene_blue} = lobby_rgb_q;
            else if (state == COUNTDOWN) {scene_red, scene_green, scene_blue} = countdown_ink_q ? 6'b11_11_11 : 6'b00_00_00;
            else if (on1_q) {scene_red, scene_green, scene_blue} = game1_rgb_q;
            else if (on2_q) {scene_red, scene_green, scene_blue} = game2_rgb_q;
            else if (divider_q) {scene_red, scene_green, scene_blue} = 6'b11_11_11;
            else if (draw1_on) {scene_red, scene_green, scene_blue} = {dr1, dg1, db1};
            else if (draw2_on) {scene_red, scene_green, scene_blue} = {dr2, dg2, db2};
            if (state == PLAYING) begin
                if (timer_panel_q) {scene_red, scene_green, scene_blue} = 6'b00_00_00;
                if (timer_ink_q) {scene_red, scene_green, scene_blue} = (state == RESULTS) ? 6'b11_00_00 : 6'b11_11_11;
            end
            if (state == RESULTS && result_valid && result_panel_q) begin
                {scene_red, scene_green, scene_blue} = result_text_ink_q ? result_rgb_q : 6'b00_00_00;
            end
        end
    end

    always_ff @(posedge pixel_clk) begin
        red <= scene_red;
        green <= scene_green;
        blue <= scene_blue;

        hsync <= hsync_q;
        vsync <= vsync_q;
    end
endmodule