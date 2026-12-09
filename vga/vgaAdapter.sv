/* 
 * vgaAdapter.sv 
 * Written by: Jerry Qiao
 * Date started: Dec 4 2026
 * ES4 Lab 7
 * Purpose: Converts a 28x28 black and white signal into vga signals.
 * 
 * THIS MODULE AUTOMATICALLY SCALES THE EVERYTHING BY 16 PIXELS
 *
 * Vga is 640x480
 */





module vgaAdapter(
    // display info with ROW, COL, and RGB
    // index = ROW * (COL_LEN * COLOR_SIZE) + COL * COLOR_SIZE + RGB_BIT_VAL
    input logic [4703:0] displayArray,

    // X and Y must be less than 28
    input logic [5:0] cursorX,
    input logic [5:0] cursorY,

    input logic clk, // feed this to pll, connect from pin '12M'
    output logic pll, // to test the oscillator

    // vga signals
    output logic [5:0] currPixel,
    output logic hsync,
    output logic vsync


);
    // controls the scaling
    localparam hScale = 16;
    localparam vScale = 16;

    logic [25:0] counter;
    initial begin 
        counter = 20'b0;
    end

    always_ff @( posedge vgaClock ) begin
        counter <= counter + 1;
    end

    int offset = (row / vScale) * 168 + (col / hScale) * 6;

    // sets the current pixel that needs to be displayed
    always_ff @( posedge vgaClock ) begin
        if (col / hScale == cursorX & row / vScale == cursorY & valid & counter[23]) begin
            currPixel <= 6'd48;
        end else if (((col < (28 * hScale)) && (row < (28 * vScale))) & valid) begin
            currPixel[0] <= displayArray[offset + 0];
            currPixel[1] <= displayArray[offset + 1];
            currPixel[2] <= displayArray[offset + 2];
            currPixel[3] <= displayArray[offset + 3];
            currPixel[4] <= displayArray[offset + 4];
            currPixel[5] <= displayArray[offset + 5];
        end else begin
            currPixel <= 0;
        end
    end

    // make vgaClock into 25 MHz
    logic vgaClock; // use this clock to feed the vga module
    mypll oscillator(
        .clock_in(clk),
	    .clock_out(vgaClock),
	    .locked()
    );
    assign pll = vgaClock;

    // give it a clock signal to receive validity, col/row, and H/Vsync
    logic valid;
    logic [9:0] row, col;
    vgaSignalProcessing signalProcessor(
        .clk(vgaClock),
        .valid(valid),
        .row(row),
        .col(col),
        .HSYNC(hsync),
        .VSYNC(vsync)
    );

endmodule