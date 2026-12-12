// combines flappy bird and math points with limit at 9999
// decimal conversion spreads over 14 clocks since we've already so many timing violations with comb

module player_total (
    input logic clk, reset, frameTick,
    input logic [13:0] flappy_score, math_score,

    output logic [13:0] total = 0,
    output logic [15:0] score_bcd = 0
);
    wire [14:0] sum = {1'b0, flappy_score} + {1'b0, math_score};

    logic [29:0] dabble = 0;
    logic [29:0] adjusted;
    wire [29:0] shifted = {adjusted[28:0], 1'b0};

    logic [3:0] steps_left = 0;
    logic [13:0] sampled_total = 14'h3fff;
    logic [15:0] converted_bcd = 0;

    always_comb begin
        adjusted = dabble;

        for (int d = 0; d < 4; d++) begin
            // again very fun syntax with +/-: to index several bits at a time
            if (dabble[14 + d*4 +: 4] >= 4'd5) adjusted[14 + d*4 +: 4] = dabble[14 + d*4 +: 4] + 4'd3;
        end
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            total <= 0;
            score_bcd <= 0;
            dabble <= 0;
            steps_left <= 0;
            sampled_total <= 14'h3fff;
            converted_bcd <= 0;
        end else begin
            total <= sum > 15'd9999 ? 14'd9999 : sum[13:0];

            if (steps_left != 0) begin
                dabble <= shifted;
                steps_left <= steps_left - 1'b1;

                if (steps_left == 1)
                    converted_bcd <= shifted[29:14];
            end else if (sampled_total != total) begin
                sampled_total <= total;
                dabble <= {16'd0, total};
                steps_left <= 14;
            end

            if (frameTick) score_bcd <= converted_bcd;
        end
    end
endmodule