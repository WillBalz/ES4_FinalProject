module draw_render # (
    // parameters for actual drawing area
    parameter int DRAW_WIDTH = 316,
    parameter int DRAW_HEIGHT = 240,
    parameter int CELL_SIZE = 8,
    parameter int CURSOR_RADIUS = 3,
    parameter int PREDICTION_X = 136,
    parameter int PREDICTION_Y = 64
)  (
    // shared inputs to connect this and flappy bird
    input logic pixel_clk, match_reset, frameTick,

    input logic playing,

    input logic [9:0] row, column,

    // where to render the drawing grid
    input logic [9:0] x_center, y_center,

    input logic visible,

    // drawing input controls. could make this a new module but it should be pretty small
    input logic up, down, left, right, click,

    // executing number guess -- digit recognizer borrows the memory read port during vga blanking
    input logic inference_active,
    input logic [9:0] inference_addr,
    output logic inference_pixel,

    output logic image_ready,
    output logic image_edited,

    // actual digit guess
    input logic [3:0] prediction,
    input logic prediction_valid,

    output logic draw_on, cursor_on,
    output logic[1:0] red, green, blue
);
    // all of this stuff is for basically discretizing the board so we can figure out
    // which specific cells are being drawn in 
    localparam int BOARD_SIZE = 28 * CELL_SIZE + 1;
    localparam int BOARD_PIXELS = 28 * CELL_SIZE;

    localparam logic [7:0] CURSOR_MAX = 8'(BOARD_PIXELS - 1);

    initial begin
        if (CELL_SIZE < 1 || CELL_SIZE > 8)
            $fatal(1, "CELL_SIZE has to be between 1 and 8 inclusive");
    end


    logic signed [11:0] board_left, board_top;
    logic signed [11:0] cursor_board_x, cursor_board_y;
    logic signed [11:0] pixel_board_x, pixel_board_y;

    // edges of the board in terms of cells
    assign board_left = $signed({2'b00, x_center}) - BOARD_SIZE / 2;
    assign board_top = $signed({2'b00, y_center}) - BOARD_SIZE / 2;

    // which pixels are responsible for the cell determined by doing integer division on the
    // cursor position above?
    assign pixel_board_x = $signed({2'b00, column}) - board_left;
    assign pixel_board_y = $signed({2'b00, row}) - board_top;

    // we should probably transform the cursor coordinates into local coordinates 
    // so it's easier to check which cell it's in
    logic signed [11:0] local_column, local_row;
    // align column/row with left/top edge of render box
    assign local_column = $signed({2'b00, column}) - ($signed({2'b00, x_center}) - DRAW_WIDTH / 2);
    assign local_row = $signed({2'b00, row}) - ($signed({2'b00, y_center}) - DRAW_HEIGHT / 2);

    logic [9:0] cursor_column, cursor_row;

    logic [7:0] cursor_x = 8'(BOARD_PIXELS / 2);
    logic [7:0] cursor_y = 8'(BOARD_PIXELS / 2);

    assign cursor_column = 10'(board_left + $signed({4'b0000, cursor_x}));
    assign cursor_row = 10'(board_top + $signed({4'b0000, cursor_y}));

    always_ff @(posedge pixel_clk) begin
        if (match_reset) begin
            // reset cursor to center
            cursor_x <= 8'(BOARD_PIXELS / 2);
            cursor_y <= 8'(BOARD_PIXELS / 2);
        end else if (frameTick && playing && image_ready && !inference_active) begin
                if (left && !right) 
                    cursor_x <= cursor_x >= 8'd2
                        ? cursor_x - 8'd2 : 8'd0;
                else if (right && !left)
                    cursor_x <= cursor_x <= CURSOR_MAX - 8'd2
                        ? cursor_x + 8'd2 : CURSOR_MAX;
                
                if (up && !down)
                    cursor_y <= cursor_y >= 8'd2
                        ? cursor_y - 8'd2 : 8'd0;
                else if (down && !up) 
                    cursor_y <= cursor_y <= CURSOR_MAX - 8'd2
                        ? cursor_y + 8'd2 : CURSOR_MAX;
        end
    end

    // find which cell the cursor and relative board pixel coord are in
    logic [4:0] cursor_cell_x, cursor_cell_y;
    logic [4:0] pixel_cell_x, pixel_cell_y;

    // for some reason it got mad when these weren't marked as unsigned
    assign pixel_cell_x = $unsigned(pixel_board_x) / CELL_SIZE;
    assign pixel_cell_y = $unsigned(pixel_board_y) / CELL_SIZE;

    // integer division to get current cell cursor is in
    assign cursor_cell_x = cursor_x / CELL_SIZE;
    assign cursor_cell_y = cursor_y / CELL_SIZE;

    // we can clump the coords together for memory purposes
    wire [9:0] write_addr = {cursor_cell_y, cursor_cell_x};

    // if we're predicting, we still want to be able to grab the predicted number. otherwise we go back to the grid
    wire [9:0] read_addr = inference_active ? inference_addr : {pixel_cell_y, pixel_cell_x};

    wire ram_pixel;

    // drawing can happen once per frame (frameTick) when someone is clicking the click button and nothing else is going on
    assign image_edited = frameTick && click && playing && image_ready && !inference_active && !match_reset;

    // wiring in for calculating scores later
    assign inference_pixel = ram_pixel;

    image_buffer image_memory (
        .clk(pixel_clk),
        .reset(match_reset),
        
        .read_addr(read_addr),
        .read_pixel(ram_pixel),

        .write_enable(image_edited),
        .write_addr(write_addr),

        .ready(image_ready)
    );

    // drawing grid
    // check if the current pixel is inside the person's drawing panel
    wire draw_now = visible && 
                    local_column >= 0 && local_column < DRAW_WIDTH &&
                    local_row >= 0 && local_row < DRAW_HEIGHT;
    // in the board area including border?
    wire board_now = pixel_board_x >= 0 && pixel_board_x < BOARD_SIZE &&
                    pixel_board_y >= 0 && pixel_board_y < BOARD_SIZE;
    // in the cells area excluding border?
    wire cell_now = pixel_board_x >= 0 && pixel_board_x < BOARD_PIXELS &&
                    pixel_board_y >= 0 && pixel_board_y < BOARD_PIXELS;
    // grid
    wire ink_now = ($unsigned(pixel_board_x) % CELL_SIZE == 0) ||
                    ($unsigned(pixel_board_y) % CELL_SIZE == 0);

    wire cursor_now;
    wire prediction_now;

    cursor_sprite #(
        .CURSOR_RADIUS(CURSOR_RADIUS)
    ) cursor (
        .column(column),
        .row(row),
        .x_cursor(cursor_column),
        .y_cursor(cursor_row),
        .cursor_on(cursor_now)
    );

    prediction_sprite #(
        .X_OFFSET(PREDICTION_X),
        .Y_OFFSET(PREDICTION_Y)
    ) result_digit (
        .column(column),
        .row(row),
        .x_center(x_center),
        .y_center(y_center),
        .digit(prediction),
        .valid(prediction_valid),
        .ink_on(prediction_now)
    );

    logic board_q, cell_q, ink_q, prediction_q;

    // the ram gets samples from read_addr on this edge
    // so the ram_pixel value and the masks below all refer ot the same screen pixel after the edge

    always_ff @(posedge pixel_clk) begin
        draw_on <= draw_now || (visible && prediction_now);
        board_q <= board_now;

        // hide ram while clearing or while the image inference owns the read port (inference_active)
        cell_q <= cell_now && image_ready && !inference_active && !match_reset;
        ink_q <= ink_now;
        cursor_on <= cursor_now;
        prediction_q <= prediction_now;
    end

    // select color for delayed pixel (delayed them with this always_ff block above)
    always_comb begin  
        {red, green, blue} = 6'b00_00_00;

        if (draw_on) begin 
            if (prediction_q) begin
                // recognized digit:
                {red, green, blue} = 6'b00_11_00;
            end else if (board_q) begin
                if (cursor_on)
                    {red, green, blue} = 6'b11_00_00;
                else if (ink_q || (cell_q && ram_pixel))
                    {red, green, blue} = 6'b11_11_11;
            end
        end
    end
endmodule