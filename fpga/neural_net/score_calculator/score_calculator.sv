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
    // Two-layer network (digit_model.npz, exported by export_fpga.py):
    //   layer 1: 784 pixels -> 12 hidden units, h = min(max(sum, 0) >> SHIFT, 255)
    //   layer 2: 12 hidden values -> 10 digit scores, largest score wins
    localparam N_HIDDEN = 12;
    localparam SHIFT = 3;            // "hidden_shift" in fpga/model_format.json
    localparam W2_START = 14'd9408;  // 12 * 784: first layer-2 weight
    localparam B2_START = 5'd12;     // first layer-2 bias

    logic [3:0] digit; //digits 0 thru 9
    logic [3:0] unit;  //hidden units 0 thru 11 (layer 1)
    logic [3:0] j;     //which hidden value is being multiplied (layer 2)
    logic [9:0] pixel; //784 pixels

    logic [4:0] image_row, image_column;

    // weight ROM stores 784 weights per hidden unit, then 12 weights per digit (created with python scripts)
    logic [13:0] weight_addr;
    logic [4:0] bias_addr;
    logic layer2; // 0 while computing hidden units, 1 while computing digit scores

    logic signed [7:0] weight_data;
    logic signed [15:0] bias_data;

    // the 12 hidden values from layer 1, each unsigned 0..255
    logic [7:0] hidden [0:N_HIDDEN-1];

    // layer 2 pipeline registers: split "pick hidden value -> multiply -> add"
    // across separate clocks so no single clock has to do all three (timing)
    logic [7:0] hidden_val;
    logic signed [7:0] weight_val;
    logic signed [16:0] product;

    // stick them together for a whole address
    assign image_addr = {image_row, image_column};

    // layer 1 biases come first in biases.mem, then the 10 layer 2 biases
    assign bias_addr = layer2 ? B2_START + {1'b0, digit} : {1'b0, unit};

    model_rom parameter_memory (
        .clk(clk),

        .weight_addr(weight_addr),
        .bias_addr(bias_addr),

        .weight_data(weight_data),
        .bias_data(bias_data)
    );

    // define some states for a state machine to handle
    // the calculation of the scores
    typedef enum logic [3:0] {
        IDLE,
        WAIT_BIAS,
        LOAD_BIAS,
        WAIT_WEIGHT,
        CAPTURE_WEIGHT,
        ADD_WEIGHT,
        FINISH_HIDDEN,
        WAIT_BIAS2,
        LOAD_BIAS2,
        WAIT_WEIGHT2,
        MUL_WEIGHT2,
        ADD_WEIGHT2,
        FINISH_DIGIT
    } state_t;

    state_t state = IDLE;

    // 19 bits cover every possible sum in both layers
    // (layer 1 needs 13 bits, layer 2 needs 17; see fpga/model_format.json)
    logic signed [18:0] accumulator;
    wire [18:0] addend = 
        layer2 
            ? {{2{product[16]}}, product}
            : {{11{weight_val[7]}}, weight_val};
    
    wire [19:0] accumulator_sum;

    ice40_add #(.WIDTH(19)) accumulator_adder (
        .a(accumulator),
        .b(addend),
        .sum(accumulator_sum)
    );
    
    logic signed [18:0] best_score;
    logic [3:0] best_digit;

    always_ff @(posedge clk) begin
        if (reset) begin
            state <= IDLE;
            busy <= 1'b0;
            done <= 1'b0;
            guess <= 0;

            digit <= 0;
            unit <= 0;
            j <= 0;
            layer2 <= 1'b0;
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
                        unit <= 0;
                        j <= 0;
                        layer2 <= 1'b0;
                        pixel <= 0;
                        image_row <= 0;
                        image_column <= 0;
                        weight_addr <= 0;

                        best_score <= 0;
                        best_digit <= 0;

                        state <= WAIT_BIAS;
                    end
                end

                // ---------------- layer 1: one hidden unit at a time ----------------

                WAIT_BIAS: begin
                    // the bias selected by the current hidden unit is read on this edge by model_rom
                    state <= LOAD_BIAS;
                end

                LOAD_BIAS: begin
                    // the weight ROM reads the sleected address
                    accumulator <= bias_data;
                    state <= CAPTURE_WEIGHT;
                end

                WAIT_WEIGHT: begin
                    //selected address is read on this clock edge
                    //since model_rom is instantiated here and tied to this clk (like in WAIT_BIAS)
                    state <= CAPTURE_WEIGHT;
                end

                CAPTURE_WEIGHT: begin
                    // rom bank selection finishes before doing calcs
                    // reuse existing weight_val reg
                    weight_val <= weight_data;
                    state <= ADD_WEIGHT;
                end

                ADD_WEIGHT: begin
                    //use the weight that just got read in
                    //only need to add for pixels that are on. 1 * weight_data = weight_data
                    if (image_pixel)
                        // it's binary multiplication (0 or 1) so we either add 1*weight or do nothing (add 0*weight)
                        accumulator <= accumulator_sum[18:0];

                    // last pixel
                    if (pixel === 10'd783) begin
                        state <= FINISH_HIDDEN;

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
                    // (after the last hidden unit this lands on W2_START, the first layer 2 weight)
                    if (weight_addr < 14'd9527) weight_addr <= weight_addr + 14'd1;
                end

                FINISH_HIDDEN: begin
                    //ReLU, then shift down and clamp so the hidden value fits in 8 bits:
                    //hidden = min(max(sum, 0) >> SHIFT, 255)
                    if (accumulator < 0)
                        hidden[unit] <= 8'd0;
                    else if ((accumulator >>> SHIFT) > 19'sd255)
                        hidden[unit] <= 8'd255;
                    else
                        hidden[unit] <= accumulator[SHIFT +: 8];

                    if (unit == N_HIDDEN - 1) begin
                        //all hidden units done, move on to the digit scores (weight_addr is already W2_START)
                        layer2 <= 1'b1;
                        digit <= 0;
                        j <= 0;
                        state <= WAIT_BIAS2;
                    end else begin
                        //next hidden unit, starting again at pixel 0
                        unit <= unit + 4'd1;

                        pixel <= 0;
                        image_row <= 0;
                        image_column <= 0;

                        state <= WAIT_BIAS;
                    end
                end

                // ---------------- layer 2: one digit score at a time ----------------

                WAIT_BIAS2: begin
                    // the bias for the current digit is read on this edge
                    state <= LOAD_BIAS2;
                end

                LOAD_BIAS2: begin
                    accumulator <= bias_data;
                    state <= WAIT_WEIGHT2;
                end

                WAIT_WEIGHT2: begin
                    // The selected ROM weight is already available
                    // so lets register both operands before multiplication
                    hidden_val <= hidden[j];
                    weight_val <= weight_data;
                    state <= MUL_WEIGHT2;
                end

                MUL_WEIGHT2: begin
                    // hidden values are multi-bit now, so this is a real multiply:
                    // signed 8-bit weight times unsigned 8-bit hidden value.
                    // The product is stored first and added on the next clock.
                    product <= weight_val * $signed({1'b0, hidden_val});
                    
                    if (weight_addr < 14'd9527) weight_addr <= weight_addr + 14'd1;
                    state <= ADD_WEIGHT2;
                end

                ADD_WEIGHT2: begin
                    accumulator <= accumulator_sum[18:0];

                    if (j == N_HIDDEN - 1) begin
                        state <= FINISH_DIGIT;
                    end else begin
                        j <= j + 4'd1;
                        state <= WAIT_WEIGHT2;
                    end
                end
                
                FINISH_DIGIT: begin
                    //now the final hidden value is included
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
                    //and start again at hidden value 0
                    //and get back to our original state to repeat the process
                    end else begin
                        digit <= digit + 4'd1;
                        j <= 0;

                        state <= WAIT_BIAS2;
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
