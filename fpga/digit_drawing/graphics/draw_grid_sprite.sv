module draw_grid_sprite # (
    parameter DRAW_WIDTH = 316,
    parameter DRAW_HEIGHT = 240,
    parameter CELL_SIZE = 7
) (
    input logic [9:0] column, row,
    input logic [9:0] x_center, y_center,

    // the whole drawing board, and then the stuff within it to be drawn
    output logic board_on, ink_on
);
    // they happen to be the same... +1 to include borders
    localparam BOARD_WIDTH = 28 * CELL_SIZE + 1;
    localparam BOARD_HEIGHT = 28 * CELL_SIZE + 1;
    logic signed [11:0] local_column, local_row;
    assign local_column = $signed({2'b00, column}) - ($signed({2'b00, x_center}) - BOARD_WIDTH / 2);
    assign local_row = $signed({2'b00, row}) - ($signed({2'b00, y_center}) - BOARD_HEIGHT / 2);

    assign board_on = local_column >= 0 && local_column < BOARD_WIDTH && local_row >= 0 && local_row < BOARD_HEIGHT;

    always_comb begin
        //default this to zero
        ink_on = 0;

        // this should be 1 pixel wide grid lines
        if (local_column >= 0 && local_column < BOARD_WIDTH
            && local_row >= 0 && local_row < BOARD_HEIGHT) begin
                ink_on = (local_column % CELL_SIZE == 0) || (local_row % CELL_SIZE == 0);
        end
    end
endmodule