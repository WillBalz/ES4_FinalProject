module flappybird_render # (
    parameter int GAME_WIDTH = 316,
    parameter int GAME_HEIGHT = 240,
    parameter int BIRD_X = 20,
    parameter int PIPE_WIDTH = 30,
    parameter int GAP = 100
) (
    input logic pixel_clk, jumpIn, match_reset, frameTick,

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

    // signed coords
    assign local_column = 
    $signed({2'b00, column}) - 
    ($signed({2'b00, x_center}) - GAME_WIDTH / 2);

    assign local_row =
        $signed({2'b00, row}) -
        ($signed({2'b00, y_center}) - GAME_HEIGHT / 2);

    assign game_on = 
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
        .pipeX(pipeX),
        .pipeY(pipeY),
        .birdHeight(birdHeight),
        .score(score),
        .score_bcd(score_bcd)
    );

    // pixel and bird position use local coords

    bird_sprite bird (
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
        .score_bcd(score_bcd),
        .panel_on(panel_on),
        .ink_on(ink_on)
    );

    // pipeY is the top of the opening and GAP is the height

    assign pipe_on = 
        local_column >= pipeX && 
        local_column < pipeX + PIPE_WIDTH &&
        (
            local_row < $signed({2'b00, pipeY}) ||
            local_row >= $signed({2'b00, pipeY}) + GAP
        );

    always_comb begin 
        // black outside this game area including vga blanking
        {red, green, blue} = 6'b00_00_00;

        if (game_on) begin
            //sky
            {red, green, blue} = 6'b01_10_11;

            //pipes cover the sky of course
            if (pipe_on) begin 
                {red, green, blue} = 6'b00_11_00;
            end

            //bird covers the pipes and the sky
            if (bird_on) begin 
                {red, green, blue} = {bird_red, bird_green, bird_blue};
            end

            //draw score over game

            if (panel_on) {red, green, blue} = 6'b00_00_00;

            if (ink_on) {red, green, blue} = 6'b11_11_11;
        end
    end
    
endmodule