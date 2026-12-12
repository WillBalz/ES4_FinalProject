// combines flappy bird and math points with limit at 9999
// decimal conversion spreads over 14 clocks since we've already so many timing violations with comb
// this is the double dabble algorithm

module player_total (
    input logic clk, reset, frameTick,
    input logic [13:0] flappy_score, math_score,

    output logic [13:0] total = 0,
    output logic [15:0] score_bcd = 0
);
    wire [14:0] sum;
    // we're using the FPGA's built-in carry chain adder !!!
    // see implementation below
    ice40_add #(.WIDTH(14)) total_adder (
        .a(flappy_score),
        .b(math_score),
        .sum(sum)
    );

    logic [29:0] dabble = 0;
    logic [29:0] adjusted;
    wire [29:0] shifted = {adjusted[28:0], 1'b0};

    logic [3:0] steps_left = 0;

    always_comb begin
        adjusted = dabble;

        for (int d = 0; d < 4; d++) begin
            // again very fun syntax with +/-: to index several bits at a time
            // we are encoding decimal in nibbles with the double dabble algo
            // if a decimal place value nibble is >= 5, we add 3 before shifting
            // so the carry ends up in the right place
            if (dabble[14 + d*4 +: 4] >= 4'd5) adjusted[14 + d*4 +: 4] = dabble[14 + d*4 +: 4] + 4'd3;
        end
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            total <= 0;
            score_bcd <= 0;
            dabble <= 0;
            steps_left <= 0;
        end else begin
            total <= sum > 15'd9999 ? 14'd9999 : sum[13:0];

            // at every frame tick, we restart the 14 clocks
            if (frameTick) begin
                dabble <= {16'd0, total};
                steps_left <= 4'd14;
            // then (we're currently in blanking since fameTick just hit)
            // we keep shifting until we've shifted all 14 places
            end else if (steps_left != 0) begin
                dabble <= shifted;
                steps_left <= steps_left - 1'b1;

                // then once we're done shifting we publish the result
                if (steps_left == 1)
                    score_bcd <= shifted[29:14];
            end
        end
    end
endmodule


// ice40 carry-chain adder
// we put -nocarry in the ini file, but we can force it to use
// carry here since speed is so important just here
module ice40_add #(
    parameter integer WIDTH = 14
) (
    input wire [WIDTH-1:0] a, b,
    output wire [WIDTH:0] sum
);
    wire [WIDTH:0] carry;
    assign carry[0] = 1'b0;

    for (genvar bit_index = 0; bit_index < WIDTH; bit_index++) begin: add_bit
        SB_CARRY chain (
            .I0(a[bit_index]),
            .I1(b[bit_index]),
            .CI(carry[bit_index]),
            .CO(carry[bit_index+1])
        );

        // 6996 is the 4-input xor truth table according to the internet
        // I0 is zero so this gets us a ^ b ^ carry 
        // this pin arrangement lets nextpnr pack the sum lookup table and
        // its carry cell all in one bunch instead of inserting extra cells
        // which is important because we are so low on logic cells
        SB_LUT4 #(.LUT_INIT(16'h6996)) sum_bit (
            .I0(1'b0),
            .I1(a[bit_index]),
            .I2(b[bit_index]),
            .I3(carry[bit_index]),
            .O(sum[bit_index])
        );
    end
        assign sum[WIDTH] = carry[WIDTH];
endmodule