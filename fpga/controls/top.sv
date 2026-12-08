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

    logic [13:0] score1, score2; // remember for when implementing the FULL game logic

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
    logic [3:0] controls_meta = 0;
    logic [3:0] controls = 0;

    // synchronizes control inputs to pixel clk
    always_ff @(posedge pixel_clk) begin
        controls_meta <= {
            buttons2[4], buttons1[4],
            buttons2[7], buttons1[7]
        };
        controls <= controls_meta;
    end

    wire frameTick = (column == 0 && row == 480);
    wire reset_down = controls[3] || controls[2];

    logic reset_previous = 0;
    logic reset_pending = 0;

    wire reset_edge = reset_down && !reset_previous;

    // shared reset pulse for both of the games
    // do it at the end of the frame basically
    wire match_reset = frameTick && (reset_pending || reset_edge);

    //remember a reset request until vertical blanking period
    //holding start causes one reset rather than continuous
    always_ff @(posedge pixel_clk) begin
        reset_previous <= reset_down;

        if (frameTick) reset_pending <= 0;
        else if (reset_edge) reset_pending <= 1;
    end


    // make instance of flappybird_render for the game
    flappybird_render left_game (
        .pixel_clk(pixel_clk),
        .frameTick(frameTick),
        .jumpIn(controls[0]),
        .match_reset(match_reset),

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

    flappybird_render right_game (
        .pixel_clk(pixel_clk),
        .frameTick(frameTick),
        .jumpIn(controls[1]),
        .match_reset(match_reset),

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

    always_comb begin
        {scene_red, scene_green, scene_blue} = 6'b00_00_00;

        if (visible) begin
            if (on1) {scene_red, scene_green, scene_blue} = {r1, g1, b1};
            else if (on2) {scene_red, scene_green, scene_blue} = {r2, g2, b2};
            else if (row < 240 &&
                    column >= 316 && column < 324)
                    {scene_red, scene_green, scene_blue} = 6'b11_11_11;
            //bottom half is black because we're playing with this for the handwriting stuff
        end 
    end

    always_ff @(posedge pixel_clk) begin
        red <= scene_red;
        green <= scene_green;
        blue <= scene_blue;

        hsync <= timing_hsync;
        vsync <= timing_vsync;
    end
endmodule