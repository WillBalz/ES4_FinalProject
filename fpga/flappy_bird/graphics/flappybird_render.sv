module flappybird_render # (
    parameter int GAME_WIDTH = 316,
    parameter int GAME_HEIGHT = 240,
    parameter int BIRD_X = 20,
    parameter int PIPE_WIDTH = 30,
    parameter int GAP = 115,
    parameter logic [5:0] BIRD_BODY_COLOR = 6'b00_11_11,
    parameter logic [5:0] BIRD_WING_COLOR = 6'b00_10_10
) (
    input logic pixel_clk, jumpIn, match_reset, frameTick,

    input logic round_reset,
    input logic playing,
    input logic [15:0] total_score_bcd,

    input logic [9:0] column,
    input logic [9:0] row,

    input logic [9:0] x_center, // parameters for WHERE to render VGA coordinates
    input logic [9:0] y_center,

    input logic visible,

    output logic game_on,

    output logic [1:0] red,
    output logic [1:0] green,
    output logic [1:0] blue,

    output logic [13:0] score
);
    logic signed [11:0] local_column, local_row;
    logic signed [10:0] pipeX;
    logic [9:0] pipeY, birdHeight;
    logic [15:0] score_bcd;

    logic bird_on, pipe_on, panel_on, ink_on; // ink is for the font for the numbers btw
    logic [1:0] bird_red, bird_green, bird_blue;

    logic [19:0] speed_bcd;
    logic speed_panel_on;
    wire [4:0] speed_digit_ink;
    wire speed_decimal_ink;

    // signed coords
    assign local_column = 
    $signed({2'b00, column}) - 
    ($signed({2'b00, x_center}) - GAME_WIDTH / 2);

    assign local_row =
        $signed({2'b00, row}) -
        ($signed({2'b00, y_center}) - GAME_HEIGHT / 2);

    wire game_now;
    assign game_now = 
        visible && 
        local_column >= 0 && local_column < GAME_WIDTH &&
        local_row >= 0 && local_row < GAME_HEIGHT;

    gameLogic #(
        .GAME_WIDTH(GAME_WIDTH),
        .GAME_HEIGHT(GAME_HEIGHT),
        .GAP(GAP),
        .BIRDX(BIRD_X),
        .PIPEWIDTH(PIPE_WIDTH)
    ) animate (
        .jumpIn(jumpIn),
        .frameTick(frameTick),
        .clk(pixel_clk),
        .match_reset(match_reset),
        .round_reset(round_reset),
        .playing(playing),
        .pipeX(pipeX),
        .pipeY(pipeY),
        .birdHeight(birdHeight),
        .score(score),
        .score_bcd(score_bcd),
        .speed_bcd(speed_bcd)
    );

    // pixel and bird position use local coords

    bird_sprite #(
    .BODY_COLOR(BIRD_BODY_COLOR),
    .WING_COLOR(BIRD_WING_COLOR)
    ) bird (
        .column(local_column[9:0]),
        .row(local_row[9:0]),
        .x(10'(BIRD_X)), // this is essentially a cast
        .y(birdHeight),
        .bird_on(bird_on),
        .red(bird_red),
        .green(bird_green),
        .blue(bird_blue)
    );

    score_sprite #(
        .GAME_WIDTH(GAME_WIDTH),
        .GAME_HEIGHT(GAME_HEIGHT)
    ) digits (
        .column(local_column[9:0]),
        .row(local_row[9:0]),
        .score_bcd(total_score_bcd),
        .panel_on(panel_on),
        .ink_on(ink_on)
    );

    score_sprite #(
        .GAME_WIDTH(GAME_WIDTH),
        .GAME_HEIGHT(GAME_HEIGHT),
        .DIGITS(5),
        .X(GAME_WIDTH - 48),
        .Y(12),
        .DECIMAL_AFTER(3)
    ) speed_display (
        .column(local_column[9:0]),
        .row(local_row[9:0]),
        .score_bcd(speed_bcd),
        .panel_on(speed_panel_on),
        .ink_on(),
        .digit_ink_out(speed_digit_ink),
        .decimal_ink_out(speed_decimal_ink)
    );

    // pipeY is the top of the opening and GAP is the height

    assign pipe_on = 
        local_column >= pipeX && 
        local_column < pipeX + PIPE_WIDTH &&
        (
            local_row < $signed({2'b00, pipeY}) ||
            local_row >= $signed({2'b00, pipeY}) + GAP
        );

    // get sprite before combining colors
    // everything here describes the same pixel
    // we're pipelining by delaying everything here first
    logic pipe_on_q, bird_on_q;
    logic panel_on_q, ink_on_q;
    logic speed_panel_on_q, speed_ink_on_q;
    logic [4:0] speed_digit_ink_q;
    logic speed_decimal_ink_q;

    logic [5:0] bird_rgb_q;

    always_ff @(posedge pixel_clk) begin
        game_on <= game_now;

        pipe_on_q <= pipe_on;
        bird_on_q <= bird_on;
        bird_rgb_q <= {bird_red, bird_green, bird_blue};

        panel_on_q <= panel_on;
        ink_on_q <= ink_on;

        speed_panel_on_q <= speed_panel_on; 

        speed_digit_ink_q <= speed_digit_ink;
        speed_decimal_ink_q <= speed_decimal_ink;
    end

    assign speed_ink_on_q = (|speed_digit_ink_q) || speed_decimal_ink_q;

    always_comb begin
        {red, green, blue} = 6'b00_00_00;

        if (game_on) begin
            // Sky
            {red, green, blue} = 6'b01_10_11;

            if (pipe_on_q)
                {red, green, blue} = 6'b00_11_00;

            if (bird_on_q)
                {red, green, blue} = bird_rgb_q;

            if (panel_on_q)
                {red, green, blue} = 6'b00_00_00;

            if (ink_on_q)
                {red, green, blue} = 6'b11_11_11;

            if (speed_panel_on_q)
                {red, green, blue} = 6'b00_00_00;

            if (speed_ink_on_q)
                {red, green, blue} = 6'b11_11_00;
        end
    end
endmodule