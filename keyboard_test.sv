/*
 * keyboard_test.sv
 * Date started: Dec 11 2026
 * ES4 Final Project
 * Purpose: tests the name_entry keyboard by itself with controller 1.
 *          Build and upload with: python keyboard.py upload
 *          Uses the same pins as the real game (fpga/controls/top.pcf).
 *
 * Start  "submits" the name: the background turns dark green and the keyboard stops responding
 * Select clears everything so you can try again
 */

module keyboard_test (
    input logic clk,                    // 12 MHz from board
    input logic controller_data,
    input logic controller_data2,       // not used, but it's in top.pcf

    output logic latch,
    output logic controller_clk,

    output logic signal,                // PLL clock debug output
    output logic hsync,
    output logic vsync,
    output logic [1:0] red,
    output logic [1:0] green,
    output logic [1:0] blue
);
    localparam logic [5:0] SUBMITTED_GREEN = 6'b00_01_00;

    // same clocks, controller reading and VGA timing as top.sv
    logic pixel_clk;
    logic controller_system_clk;

    mypll pll (
        .clock_in(clk),
        .clock_out(signal),
        .global_clk(pixel_clk),
        .locked()
    );

    SB_HFOSC #(
        .CLKHF_DIV("0b00")
    ) controller_osc (
        .CLKHFPU(1'b1),
        .CLKHFEN(1'b1),
        .CLKHF(controller_system_clk)
    );

    logic [7:0] buttons1;

    controller_pair controllers (
        .clk(controller_system_clk),
        .data1(controller_data),
        .data2(controller_data2),
        .latch(latch),
        .controller_clk(controller_clk),
        .buttons1(buttons1),
        .buttons2()
    );

    logic [9:0] column, row;
    logic timing_hsync, timing_vsync, visible;

    vga display_timing (
        .pixel_clk(pixel_clk),
        .column(column),
        .row(row),
        .hsync(timing_hsync),
        .vsync(timing_vsync),
        .visible(visible)
    );

    // synchronize the buttons to the pixel clock, same as top.sv
    logic [7:0] buttons1_meta = 0, buttons1_pixel = 0;

    wire select_down = buttons1_pixel[5];

    // set when Start is pressed, cleared by Select
    logic finished = 0;

    logic name_done;
    logic [5:0] keyboard_rgb;

    name_entry keyboard (
        .clk(pixel_clk),
        .reset(select_down),
        .buttons(finished ? 8'd0 : buttons1_pixel),     // ignore the controller after Start
        .column(column),
        .row(row),
        // "PLAYER 1", [0] is the leftmost character
        .title({7'd49, 7'd32, 7'd82, 7'd69, 7'd89, 7'd65, 7'd76, 7'd80}),
        .color(6'b11_11_00),
        .name(),
        .len(),
        .done(name_done),
        .rgb(keyboard_rgb)
    );

    // name_entry's rgb is 3 clocks behind column/row, so delay the sync signals
    // and visible by 3 clocks too (then everything gets 1 more clock at the output)
    logic [2:0] hsync_delay, vsync_delay, visible_delay;

    always_ff @(posedge pixel_clk) begin
        buttons1_meta <= buttons1;
        buttons1_pixel <= buttons1_meta;

        if (select_down) finished <= 0;
        else if (name_done) finished <= 1;

        hsync_delay <= {hsync_delay[1:0], timing_hsync};
        vsync_delay <= {vsync_delay[1:0], timing_vsync};
        visible_delay <= {visible_delay[1:0], visible};

        hsync <= hsync_delay[2];
        vsync <= vsync_delay[2];

        // the green background only goes in the visible area: monitors use the blanking
        // time as their black level, and color there tints the whole screen
        if (finished && keyboard_rgb == 0 && visible_delay[2])
            {red, green, blue} <= SUBMITTED_GREEN;
        else
            {red, green, blue} <= keyboard_rgb;
    end
endmodule
