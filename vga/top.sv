/* 
 * vga.sv 
 * Written by: Jerry Qiao
 * Date started: Dec 5 2026
 * ES4 Lab 7
 * Purpose: Wrapper. Generates a signal and produces VGA signals
 *
 * Vga is 640x480
 */


module top(
    input logic clk, // feed this to pll, connect from pin '12M'
    output logic pll, // to test the oscillator

    // vga signals
    output logic [5:0] rgb,
    output logic hsync,
    output logic vsync,

    // this pin only serves to simplify wiring
    output logic gnd = 0

);

    localparam logic [5:0] drawGridRows = 28;
    localparam logic [5:0] drawGridCols = 28;

    //MSB -> LSB RRGGBB
    localparam int colorBits = 6;


    // generates a 28x28 checkered RGB pattern
    logic [drawGridRows * drawGridCols * colorBits - 1:0] displayArray;
    initial begin
        for (logic [5:0] r = 0; r < drawGridRows; r++) begin
            for (logic [5:0] c = 0; c < drawGridCols; c++) begin
                if (r[0] ^ c[0] == 1'b1)begin
                    displayArray [r * 168 + c * 6 + 0] = 1'b0;
                    displayArray [r * 168 + c * 6 + 1] = 1'b0;
                    displayArray [r * 168 + c * 6 + 2] = 1'b1;
                    displayArray [r * 168 + c * 6 + 3] = 1'b1;
                    displayArray [r * 168 + c * 6 + 4] = 1'b0;
                    displayArray [r * 168 + c * 6 + 5] = 1'b0;

                end else begin
                    displayArray [r * 168 + c * 6 + 0] = 1'b0;
                    displayArray [r * 168 + c * 6 + 1] = 1'b0;
                    displayArray [r * 168 + c * 6 + 2] = 1'b0;
                    displayArray [r * 168 + c * 6 + 3] = 1'b0;
                    displayArray [r * 168 + c * 6 + 4] = 1'b0;
                    displayArray [r * 168 + c * 6 + 5] = 1'b0;
                end
            end
        end
    end


    // sends it off to be processed and return the results
    vgaAdapter myAdapter(
        .displayArray(displayArray),
        // X and Y must be less than 28
        .cursorX(6'b0),
        .cursorY(6'b1),
        .clk(clk),
        .pll(pll),
        .currPixel(rgb),
        .hsync(hsync),
        .vsync(vsync)
    );
endmodule