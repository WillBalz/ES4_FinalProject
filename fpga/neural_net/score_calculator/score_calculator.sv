module score_calculator (
    input logic clk,
    input logic reset,

    // one clock request to begin a new recognition job
    input logic start,

    // request one drawing cell from the frame buffer, 
    // so we can do the affine computation bit by bit, rather than reading in 
    // 784 bits at a time
    output logic [9:0] image_addr,

    input logic image_pixel,

    output logic busy,

    // one clock pulse when the guess is updated
    output logic done,

    output logic [3:0] guess
);

    logic [3:0] digit; //digits 0 thru 9
    logic [9:0] pixel; //784 pixels

    logic [4:0] image_row, image_column;

    // weight ROM stores the 784 weights per candidate digit by pulling from ROM (created with python scripts)
    logic [12:0] weight_addr;
    
    logic signed [7:0] weight_data;
    logic signed [15:0] bias_data;

    // stick them together for a whole address
    assign image_addr = {image_row, image_column};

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
        IDLE,
        WAIT_BIAS,
        LOAD_BIAS,
        WAIT_WEIGHT,
        ADD_WEIGHT,
        FINISH_DIGIT
    } state_t;

    state_t state = IDLE;

    // 19 bits cover all possible sums of
    // 784 signed 8-bit weights and one signed 2-byte bias
    logic signed [18:0] accumulator;
    logic signed [18:0] best_score;
    logic [3:0] best_digit;

    always_ff @(posedge clk) begin
        if (reset) begin
            state <= IDLE;
            busy <= 1'b0;
            done <= 1'b0;
            guess <= 0;

            digit <= 0;
            pixel <= 0;
            image_row <= 0;
            image_column <= 0;
            weight_addr <= 0;

            accumulator <= 0;
            best_score <= 0;
            best_digit <= 0;
        end else begin
            // done is low and only FINISH_DIGIT makes it high
            done <= 1'b0;
            case (state)
                IDLE: begin
                    if (start) begin
                        // start new calculation without affecting the drawing on the screen
                        busy <= 1'b1;

                        digit <= 0;
                        pixel <= 0;
                        image_row <= 0;
                        image_column <= 0;
                        weight_addr <= 0;

                        best_score <= 0;
                        best_digit <= 0;

                        state <= WAIT_BIAS;
                    end
                end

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
                    if (image_pixel) 
                        // it's binary multiplication (0 or 1) so we either add 1*weight or do nothing (add 0*weight)
                        accumulator <= accumulator + weight_data;

                    // last pixel
                    if (pixel === 10'd783) begin
                        state <= FINISH_DIGIT;

                    end else begin
                        pixel <= pixel + 10'd1;
                        //skip unused columns 28 through 31 (only used 0 through 27) in image RAM
                        if (image_column == 5'd27) begin
                        image_column <= 0;
                        image_row <= image_row + 5'd1;
                        end else begin 
                            image_column <= image_column + 5'd1;
                        end

                        state <= WAIT_WEIGHT;
                    end

                    // gotta move through weights
                    if (weight_addr < 13'd7839) weight_addr <= weight_addr + 13'd1;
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
                        guess <= accumulator > best_score ? digit : best_digit;

                        busy <= 1'b0;
                        done <= 1'b1;
                        state <= IDLE;
                    //otherwise, we increment the digit
                    // and start at beginning of the drawing area (pixel 0)
                    //and get back to our original state to repeat the process
                    end else begin
                        digit <= digit + 4'd1;

                        pixel <= 0;
                        image_row <= 0;
                        image_column <= 0;

                        state <= WAIT_BIAS;
                    end
                end

                default: begin
                    state <= IDLE;
                    busy <= 1'b0;
                end
            endcase
        end
    end
endmodule