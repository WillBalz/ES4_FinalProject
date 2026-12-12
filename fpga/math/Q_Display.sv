module Q_Display (
    input logic pixel_clk,
    //telling when to switch questions
    input logic frame_latch,
    input logic [5:0] qid,
    input logic glyph_read,
    input logic [3:0] glyph_slot,

    output logic [20:0] glyph_word,
    output logic glyph_valid = 1'b0,
    output logic [5:0] shown_qid = 6'd0,
    output logic [1:0] shown_difficulty = 2'd0,
    output logic shown_valid = 1'b0
);

    logic [20:0] questions [0:799];
    logic [1:0] difficulty [0:49];

    initial begin
        $readmemh("questions.mem", questions);
        $readmemh("difficulty.mem", difficulty);
    end

    always_ff@(posedge pixel_clk) begin
        if (frame_latch) begin
            //checking if the question id is valid
            shown_valid <= (qid < 6'd50);

            if (qid < 6'd50) begin
                shown_qid <= qid;
                shown_difficulty <= difficulty[qid];
            end
        end

        glyph_valid <= glyph_read && shown_valid;
        if (glyph_read && shown_valid) begin
            glyph_word <= questions[{shown_qid, glyph_slot}];
        end
    end
endmodule

