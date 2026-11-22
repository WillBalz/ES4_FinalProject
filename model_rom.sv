// Parameter storage for the trained 784 -> 10 model, targeting iCE40UP5K.
// Run `python3 export_fpga.py` from the Python project to create the .mem files.
// Default paths assume the HDL build/simulator runs from this fpga directory.
// Override the file parameters if your build runs from another directory.
// Yosys reads the files at build time; their data becomes configuration bits.
// Use initialized EBR (block RAM), NOT the UP5K's uninitialized SPRAM.
//
// Both output ports are synchronous: set addresses BEFORE a rising edge;
// the corresponding values appear just AFTER that edge. A controller using
// always_ff at that same edge sees the previous values. Account for latency.
// No reset is needed for ROM contents. Outputs are unspecified until read.
//
// Weights: signed 8-bit, round(original * 64).
// Biases: signed 16-bit, round(original * 64).
// Weight address: digit * 784 + pixel, valid 0..7839.
// Bias address: digit, valid 0..9. Keep both addresses in range.
// Pixel: row * 28 + column; define image[0] as the TOP-LEFT pixel.
// A textual 784-bit literal puts its rightmost character in image[0].
//
// In your controller, sign-extend each value before accumulating:
//   accumulator <= {{16{bias_data[15]}}, bias_data};
//   if (pixel_on)
//       accumulator <= accumulator + {{24{weight_data[7]}}, weight_data};
// Declare accumulator AND best_score as logic signed [31:0].
// Compare completed scores as signed numbers. Initialize the best score from
// digit 0 (not zero: every score can be negative). On ties keep the lower digit.
// The classifier outputs a 4-bit digit 0..9; a seven-segment decoder is separate.

module model_rom #(
    parameter WEIGHTS_FILE = "weights.mem",
    parameter BIASES_FILE  = "biases.mem"
) (
    input  logic               clk,
    input  logic        [12:0] weight_addr,
    input  logic         [3:0] bias_addr,
    output logic signed  [7:0] weight_data,
    output logic signed [15:0] bias_data
);
    // Synchronous reads allow Yosys to map the large array into EBR.
    (* ram_style = "block" *) logic signed [7:0] weights [0:7839];
    logic signed [15:0] biases [0:9];

    initial begin
        $readmemh(WEIGHTS_FILE, weights, 0, 7839);
        $readmemh(BIASES_FILE, biases, 0, 9);
    end

    always_ff @(posedge clk) begin
        weight_data <= weights[weight_addr];
        bias_data <= biases[bias_addr];
    end
endmodule
