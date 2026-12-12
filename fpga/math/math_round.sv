// Q_Display gives positioned characters and this file 
// will basically draw them over multiple clock ticks

module math_round #(
    parameter logic [13:0] EASY_POINTS = 14'd10,
    parameter logic [13:0] MEDIUM_POINTS = 14'd20,
    parameter logic [13:0] HARD_POINTS = 14'd30,
    parameter int X = 240,
    parameter int Y = 344
) (
    input logic clk,
    input logic reset,
    input logic enabled,
    input logic accept_answers,
    input logic frameTick,

    input logic [9:0] column,
    input logic [9:0] row,

    input logic [3:0] prediction1,
    input logic [3:0] prediction2,
    input logic valid1, valid2,
    input logic edited1, edited2,
    input logic clear1, clear2,

    output logic [13:0] bonus1 = 0,
    output logic [13:0] bonus2 = 0,
    output wire question_ready,
    output logic clear_drawings = 0,

    output logic panel_on = 0,
    output wire [5:0] rgb,

    output wire [6:0] font_ch,
    output wire [3:0] font_row,
    input wire [15:0] font_bits
);
    typedef enum logic [3:0] {
        WAIT_FRAME,
        PICK_ID,
        LATCH_ID,
        CLEAR_IMAGE,
        REQUEST_GLYPH,
        WAIT_GLYPH,
        FETCH_FONT,
        PAINT_GLYPH,
        PUBLISH,
        ACTIVE,
        AWARD_POINTS
    } phase_t;

    phase_t phase = WAIT_FRAME;

    logic winner1 = 0;
    logic winner2 = 0;

    logic [15:0] random_state = 16'h1ace;
    logic [5:0] qid = 0;
    logic have_previous_question = 0;

    logic [3:0] answers [0:49];
    initial $readmemh("answers.mem", answers);

    logic [3:0] expected_answer = 0;
    logic [3:0] glyph_slot = 0;
    logic [20:0] glyph = 0;

    wire [20:0] glyph_word;
    wire glyph_valid;
    wire [1:0] shown_difficulty;
    wire shown_valid;

    Q_Display questions (
        .pixel_clk(clk),
        .frame_latch(enabled && phase == LATCH_ID),
        .qid(qid),
        .glyph_read(enabled && phase == REQUEST_GLYPH),
        .glyph_slot(glyph_slot),
        .glyph_word(glyph_word),
        .glyph_valid(glyph_valid),
        .shown_qid(),
        .shown_difficulty(shown_difficulty),
        .shown_valid(shown_valid)
    );

    // the pseudo random isn't reset every round since that would make it even less random
    // we'll let time in the lobby affect the sequence

    always_ff @(posedge clk) begin
        // lfsr
        random_state <= {
            random_state[14:0],
            random_state[15] ^ random_state[13] ^
            random_state[12] ^ random_state[10]
        };
    end

    logic previous_valid1 = 0;
    logic previous_valid2 = 0;

    always_ff @(posedge clk) begin
        if (reset) begin
            previous_valid1 <= 0;
            previous_valid2 <= 0;
        end else begin
            previous_valid1 <= valid1;
            previous_valid2 <= valid2;
        end
    end

    wire fresh1 = valid1 && !previous_valid1 && !edited1 && !clear1;
    wire fresh2 = valid2 && !previous_valid2 && !edited2 && !clear2;

    wire correct1 = fresh1 && prediction1 == expected_answer;
    wire correct2 = fresh2 && prediction2 == expected_answer;

    logic [13:0] points;

    always_comb begin
        case (shown_difficulty)
            2'd0: points = EASY_POINTS;
            2'd1: points = MEDIUM_POINTS;
            2'd2: points = HARD_POINTS;
            default: points = 0;
        endcase
    end

    function automatic logic [13:0] add_points(
        input logic [13:0] old_score,
        input logic [13:0] increment
    );
        logic [14:0] sum;
        begin
            sum = {1'b0, old_score} + {1'b0, increment};
            add_points = sum > 15'd9999 ? 14'd9999 : sum[13:0];
        end
    endfunction

    assign question_ready = enabled && phase == ACTIVE && shown_valid;

    logic image_visible = 0;

    logic [12:0] clear_address = 0;
    logic [3:0] paint_x = 0;
    logic [3:0] paint_y = 0;

    wire small_glyph = glyph[7];
    wire [3:0] last_pixel = small_glyph ? 4'd7 : 4'd15;

    // "|" means integral
    // but font_rom has the actual integral sign glpyh at code 127
    assign font_ch = glyph[6:0] == 7'd124 ? 7'd127 : glyph[6:0];

    assign font_row = small_glyph ? {paint_y[2:0], 1'b0} : paint_y;

    wire [3:0] font_column = small_glyph ? {paint_x[2:0], 1'b0} : paint_x;

    wire [8:0] destination_x = {1'b0, glyph[20:13]} + {5'b0, paint_x};

    wire [5:0] destination_y = {1'b0, glyph[12:8]} + {2'b0, paint_y};

    logic [15:0] paint_bits = 0;
    always_ff @(posedge clk) paint_bits <= font_bits;
    wire paint_ink = paint_bits[4'd15 - font_column];

    wire paint_in_bounds = destination_x < 9'd160 && destination_y < 6'd32;

    (* ram_style = "block" *) logic pixels [0:8191];

    wire [9:0] local_x = column - 10'(X);
    wire [9:0] local_y = row - 10'(Y);

    wire [12:0] read_address = {local_y[4:0], local_x[7:0]};
    logic pixel_q;
    
    // one read and one write port with the clock
    always_ff @(posedge clk) begin
        pixel_q <= pixels[read_address];

        panel_on <= image_visible && local_x < 10'd160 && local_y < 10'd32;


        if (!reset && enabled) begin
            if (phase == CLEAR_IMAGE)
                pixels[clear_address] <= 1'b0;
            else if (phase == PAINT_GLYPH && paint_in_bounds && paint_ink)
                pixels[{destination_y[4:0], destination_x[7:0]}] <= 1'b1;
        end
    end

    logic [5:0] ink_color;

    always_comb begin
        case (shown_difficulty)
            2'd0: ink_color = 6'b11_11_11;
            2'd1: ink_color = 6'b11_11_00;
            2'd2: ink_color = 6'b00_11_11;
            default: ink_color = 6'b11_11_11;
        endcase
    end

    assign rgb = panel_on && pixel_q ? ink_color : 6'b00_00_00;

    always_ff @(posedge clk) begin
        clear_drawings <= 0;

        if (reset) begin
            phase <= WAIT_FRAME;
            qid <= 0;
            have_previous_question <= 0;
            expected_answer <= 0;
            glyph_slot <= 0;
            glyph <= 0;
            clear_address <= 0;
            paint_x <= 0;
            paint_y <= 0;
            image_visible <= 0;
            winner1 <= 0;
            winner2 <= 0;
            bonus1 <= 0;
            bonus2 <= 0;
        end else if (enabled) begin
            case (phase)
                WAIT_FRAME: begin
                    if (frameTick) begin
                        image_visible <= 0;
                        clear_drawings <= 1;
                        phase <= PICK_ID;
                    end
                end

                PICK_ID: begin
                    if (random_state[5:0] < 6'd50 &&
                        (!have_previous_question ||
                        random_state[5:0] != qid)) begin
                            qid <= random_state[5:0];
                            have_previous_question <= 1;
                            phase <= LATCH_ID;
                        end
                end

                LATCH_ID: begin
                    expected_answer <= answers[qid];
                    clear_address <= 0;
                    phase <= CLEAR_IMAGE;
                end

                CLEAR_IMAGE: begin
                    if (clear_address == 13'd8191) begin
                        glyph_slot <= 0;
                        phase <= REQUEST_GLYPH;
                    end else begin
                        clear_address <= clear_address + 1'b1;
                    end
                end

                REQUEST_GLYPH: begin
                    phase <= WAIT_GLYPH;
                end

                WAIT_GLYPH: begin
                    if (glyph_valid) begin
                        if (glyph_word == 21'd0) begin
                            if (glyph_slot == 4'd15)
                                phase <= PUBLISH;
                            else begin
                                glyph_slot <= glyph_slot + 1'b1;
                                phase <= REQUEST_GLYPH;
                            end
                            // non empty glyph
                        end else begin
                            glyph <= glyph_word;
                            paint_x <= 0;
                            paint_y <= 0;
                            phase <= FETCH_FONT;
                        end
                    end
                end

                FETCH_FONT: begin
                    phase <= PAINT_GLYPH;
                end

                PAINT_GLYPH: begin
                    if (paint_x == last_pixel) begin
                        paint_x <= 0;

                        if (paint_y == last_pixel) begin
                            paint_y <= 0;

                            if (glyph_slot == 4'd15) begin
                                phase <= PUBLISH;
                            end else begin
                                glyph_slot <= glyph_slot + 1'b1;
                                phase <= REQUEST_GLYPH;
                            end
                        end else begin
                            paint_y <= paint_y + 1'b1;
                            phase <= FETCH_FONT;
                        end
                    end else begin
                        paint_x <= paint_x + 1'b1;
                    end
                end

                PUBLISH: begin
                    if (frameTick) begin
                        image_visible <= 1;
                        phase <= ACTIVE;
                    end
                end

                ACTIVE: begin
                    if (accept_answers && (correct1 || correct2)) begin
                        winner1 <= correct1;
                        winner2 <= correct2;

                        phase <= AWARD_POINTS;
                    end
                end

                AWARD_POINTS: begin
                    if (winner1) bonus1 <= add_points(bonus1, points);
                    if (winner2) bonus2 <= add_points(bonus2, points);

                    phase <= WAIT_FRAME;
                end

                default: phase <= WAIT_FRAME;
            endcase
        end
    end
endmodule