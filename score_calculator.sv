module score_calculator (
    input logic [783:0] bit_string,
    input logic clk,
    input logic reset,
    output logic [3:0] guess
);

    logic [3:0] digit; //digits 0 thru 9
    logic [9:0] pixel; //784 pixels

    logic [12:0] weight_addr;
    
    logic signed [7:0] weight_data;
    logic signed [15:0] bias_data;

    assign weight_addr = digit * 13'd784 + pixel; // this computes where a weight is stored in memory. 
                                                // we have a great little scheme. there are 784 weights per digit,
                                                // so the weights for the number 0 are stored in the first 0-783 bits 
                                                // of memory, the weights for the number 1 are 784-1567, etc.

    model_rom parameter_memory (
        .clk(clk),
        .weight_addr(weight_addr),
        .bias_addr(digit), // only 1 bias per digit, so this works fine
        .weight_data(weight_data),
        .bias_data(bias_data)
    );

    // define some states for a state machine to handle 
    // the calculation of the scores
    typedef enum logic [2:0] {
        WAIT_BIAS,
        LOAD_BIAS,
        WAIT_WEIGHT,
        ADD_WEIGHT,
        FINISH_DIGIT,
        DONE
    } state_t;

    state_t state;
    logic signed [31:0] accumulator;
    logic signed [31:0] best_score;
    logic [3:0] best_digit;

    always_ff @(posedge clk) begin
        if (reset) begin
            state <= WAIT_BIAS;
            digit <= 0;
            pixel <= 0;
            accumulator <= 0;
            best_score <= 0;
            best_digit <= 0;
            guess <= 0;
        end else begin
            case (state)
                WAIT_BIAS: begin
                    // the bias selected by the current digit is read on this edge by model_rom
                    state <= LOAD_BIAS;
                end
                LOAD_BIAS: begin
                    // the score sum for this digit starts with the affine addition of the bias
                    accumulator <= bias_data;
                    state <= WAIT_WEIGHT;
                end

                WAIT_WEIGHT: begin
                    //selected address is read on this clock edge 
                    //since model_rom is instantiated here and tied to this clk (like in WAIT_BIAS)
                    state <= ADD_WEIGHT;
                end

                ADD_WEIGHT: begin
                    //use the weight that just got read in
                    //only need to add for pixels that are on. 1 * weight_data = weight_data
                    if (bit_string[pixel]) 
                        accumulator <= accumulator + weight_data;

                    if (pixel === 10'd783) begin
                        state <= FINISH_DIGIT;
                    end else begin
                        pixel <= pixel + 10'd1;
                        state <= WAIT_WEIGHT;
                    end
                end
                
                FINISH_DIGIT: begin
                    //now the final pixel is included
                    //these conditions are self explanatory
                    if (digit == 0 || accumulator > best_score) begin
                        best_score <= accumulator;
                        best_digit <= digit;
                    end
                    
                    //if we've reached digit 9, we're done
                    if (digit == 4'd9) begin
                        state <= DONE;
                    //otherwise, we increment the digit
                    // and start at beginning of the drawing area (pixel 0)
                    //and get back to our original state to repeat the process
                    end else begin
                        digit <= digit + 4'd1;
                        pixel <= 0;
                        state <= WAIT_BIAS;
                    end
                end

                DONE: begin
                    //now that the best digit has been decided
                    guess <= best_digit;
                end
            endcase
        end
    end

endmodule
