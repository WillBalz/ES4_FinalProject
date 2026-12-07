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
