module cursor_sprite # (
    parameter DRAW_WIDTH = 316,
    parameter DRAW_HEIGHT = 240,
    parameter CURSOR_RADIUS = 3
) (
    input logic [9:0] column, row,
    
    input logic [9:0] x_cursor, y_cursor,

    output logic cursor_on
);

    logic signed [11:0] dx, dy;

    assign dx = $signed({2'b00, column}) - $signed({2'b00, x_cursor});
    assign dy = $signed({2'b00, row}) - $signed({2'b00, y_cursor});

    always_comb begin
        cursor_on = 1'b0;
        // eqn for a circle
        for (int y = -CURSOR_RADIUS; y <= CURSOR_RADIUS; y++) begin
            for (int x = -CURSOR_RADIUS; x <= CURSOR_RADIUS; x++) begin
                if (x*x + y*y <= CURSOR_RADIUS*CURSOR_RADIUS) 
                    if (dx == x && dy == y) cursor_on = 1'b1;
            end
        end
    end
endmodule