module flappybird_render (
    iput logic pixel_clk,
    input logic [9:0] column,
    input logic [9:0] row,
    input logic [9:0] x_center, // parameters for WHERE to render
    input logic [9:0] y_center,
    input logic visible,
    output logic [1:0] red,
    output logic [1:0] green,
    output logic [1:0] blue
);

logic bird_on;
logic [1:0] bird_red, bird_green, bird_blue;


logic [9:0] BIRD_HEIGHT = 10d'100;
logic [9:0] BIRD_XPOS = 10d'100;

bird_sprite bird (
    .column(column), 
    .row(row),
    .x(x_center + BIRD_XPOS),
    .y(y_center + BIRD_HEIGHT),
    .bird_on(bird_on),
    .red(bird_red),
    .green(bird_green),
    .blue(bird_blue)

);


endmodule