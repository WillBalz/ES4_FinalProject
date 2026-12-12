module model_rom #(
    parameter WEIGHTS_FILE = "weights.mem",
    parameter BIASES_FILE  = "biases.mem"
) (
    input  logic               clk,
    input  logic        [13:0] weight_addr,
    input  logic         [4:0] bias_addr,
    output logic signed  [7:0] weight_data,
    output logic signed [15:0] bias_data
);
    // weights 0..9407:    layer 1, address = hidden * 784 + pixel  (12 hidden units)
    // weights 9408..9527: layer 2, address = 9408 + digit * 12 + hidden
    // biases  0..11:      layer 1, one per hidden unit
    // biases  12..21:     layer 2, one per digit
    // Synchronous reads allow Yosys to map the large array into EBR.
    (* ram_style = "block" *) logic signed [7:0] weights [0:9527];
    logic signed [15:0] biases [0:21];

    initial begin
        $readmemh(WEIGHTS_FILE, weights, 0, 9527);
        $readmemh(BIASES_FILE, biases, 0, 21);
    end

    always_ff @(posedge clk) begin
        weight_data <= weights[weight_addr];
        bias_data <= biases[bias_addr];
    end
endmodule
