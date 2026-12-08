module cursor (
    input logic controller_data,
    output logic [5:0] x = 6'd0,
    output logic [5:0] y = 6'd0,
    output logic draw = 1'd0,
    output logic latch,
    output logic controller_clk,
    output logic jump
);
    localparam logic [5:0] X_MAX = 6'd28;
    localparam logic [5:0] Y_MAX = 6'd28;

    logic clk;
    logic buttons_valid;
    logic [7:0] buttons;

    //Internal 48 MHz oscillator
    SB_HFOSC #(
        .CLKHF_DIV("0b00")
    ) osc (
        .CLKHFPU(1'b1),
        .CLKHFEN(1'b1),
        .CLKHF(clk)
    );


counter u_counter (
    .clk(clk),
    .controller_data(controller_data),
    .buttons(buttons),
    .buttons_valid(buttons_valid),
    .latch(latch),
    .controller_clk(controller_clk)
);

always_ff @(posedge clk) begin
    if (buttons_valid) begin
        case (buttons[1:0])  //left, right
            2'b01: if (x < X_MAX) x <= x + 6'd1;
            2'b10: if (x > 6'd0) x <= x - 6'd1;
            default: ;
        endcase

        case (buttons[3:2])  // {Down, Up}
            2'b01: if (y > 6'd0)  y <= y - 6'd1;
            2'b10: if (y < Y_MAX) y <= y + 6'd1;
            default: ;
        endcase

        draw <= buttons[7];  // A
    end
end

always_ff @(posedge u_counter) begin
    
end

endmodule