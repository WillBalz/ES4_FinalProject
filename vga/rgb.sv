/* 
 * rgb.sv  
 * Written by: Jerry Qiao
 * Date started: Dec 4 2026
 * ES4 Lab 7
 * Purpose: Determine what RGB values to send to output when given current 
 *          row value, column value, and validity
 *
 * Note: The current RGB values generates an arbitrary pattern. The final
 *       project should use input to determine what to display
 */

module rgb(
    input logic [5:0] inColor,
    input logic clk, // added to remove glitches
    input logic valid, // should we display anything at all?
    input logic [9:0] row, // what row are we on?
    input logic [9:0] col, // what color are we on?
    output logic [5:0] outColor // 6 bit RGB output
);
    always_ff @( posedge clk ) begin : patternGenerator
        if (valid) begin
            //                               BBGGRR
            // to display a white pixel (aka 6'b111111)
            outColor <= inColor;
        end else begin
            outColor <= 0;
        end    
    end    
endmodule