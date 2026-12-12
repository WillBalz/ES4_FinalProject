/* 
 * vgaSignalProcessing.sv  
 * Written by: Jerry Qiao
 * Date started: Dec 4 2026
 * ES4 Lab 7
 * Purpose: Sort out the protocol communication in vga communication. 
            Like vsync and hsync
 */

module vgaSignalProcessing(
    input logic clk,
    // should the RGB display anything?
    output logic valid,
    // which line are displaying?
    output logic [9:0] row,
    // which pixel are we displaying on this line
    output logic [9:0] col,

    output logic HSYNC,
    output logic VSYNC
);
    initial begin
        row = 10'd0;
        col = 10'd0;
    end

    always_ff @(posedge clk) begin
        col <= (col + 1) % 800;
        // increment row by 1 every 800 pixels in col
        row <= (col % 800 == 0) ? (row + 1) % 525 : row;
    end

    // 800 cols. First 640 is visible area, fporch, HSYNC, bporch
    assign HSYNC = ~((640 + 16 <= col) & col < 800 - 48);

    // 525 rows. First 480 is visible area, fporch, vsync, bporch
    assign VSYNC = ~((480 + 10 <= row) & row < 525 - 33);
    assign valid = HSYNC & VSYNC;
endmodule