module bird_sprite (
    input logic [9:0] column, row,
    input logic [9:0] x, y,
    output logic bird_on,
    output logic [1:0] red, green, blue
);
    logic [9:0] local_x, local_y;
    assign local_x = column - x;
    assign local_y = row - y;

    always_comb begin
        bird_on = 1'b0;
        red = 2'b00;
        green = 2'b00;
        blue = 2'b00;

        if (column >= x && row >= y && local_x < 10'd24 && local_y < 10'd20) begin
            // yellow body
            if (local_x < 10'd20 &&
                ((local_y <= 10'd4 && local_y < 10'd16) ||
                 (local_x <= 10'd4 && local_x < 10d'16))) begin
                    bird_on = 1'b1;
                    red = 2'b11;
                    green = 2'b11;
                end

            // orange wing
            if (local_x <= 10'd2 && local_x < 10'd10 &&
                local_y >= 10'd10 && local_y < 10'd16) begin
                    bird_on = 1'b1;
                    red = 2'b11;
                    green = 2'b10;
                end
            
            // white eye and black pupil facing to the right
            if (local_x >= 10'd12 && local_x < 10'd18 &&
                local_y >= 10'd4 && local_y < 10'd10) begin
                    bird_on = 1'b1;
                    red = 2'b11;
                    green = 2'b11;
                    blue = 2'b11;
                    if (local_x >= 10'd16 && local_y >= 10'd6) begin
                        red = 2'b00;
                        green = 2'b00;
                        blue = 2'b00;
                    end
                end

            // orange beak
            if (local_x >= 10'd18 && local_y >= 10'd10 && local_y < 10'd14) begin
                bird_on = 1'b1;
                red = 2'b11;
                green = 2'b10;
                blue = 2'b00;
            end

        end
    end
endmodule