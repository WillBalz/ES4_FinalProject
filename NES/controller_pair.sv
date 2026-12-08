module controller_pair (
    input logic clk, data1, data2,
    output logic latch, controller_clk,
    output logic [7:0] buttons1 = 0,
    output logic [7:0] buttons2 = 0
);

    logic [17:0] count = 0;
    wire [8:0] slot = count[17:9];
    wire polling = (slot >= 1 && slot <= 8);
    // btw a wire just updates whenever its driver changes
    // so not really a variable, but a way to pipe data quickly

    logic [1:0] data_meta = 2'b11;
    logic [1:0] data_sync = 2'b11;
    logic [7:0] shift1 = 0, shift2 = 0;
    logic sample_bit = 0, last_bit = 0;

    assign latch = (slot == 0);
    assign controller_clk = polling && count[8];

    always_ff @(posedge clk) begin
        // poll every 5 ms with the 48 MHz clock
        count <= (count == 18'd239999)
            ? 18'd0 : count + 18'd1;

        data_meta <= {data2, data1};
        data_sync <= data_meta;

        // Decode one cycle early so the shift-register enable is registered.
        // Sampling still occurs at count[8:0] == 255, just as before.
        sample_bit <= polling && count[8:0] == 9'd254;
        last_bit <= (slot == 8) && count[8:0] == 9'd254;

        if (latch) begin
            shift1 <= 0;
            shift2 <= 0;
        end else if (sample_bit) begin
            shift1 <= {shift1[6:0], data_sync[0]};
            shift2 <= {shift2[6:0], data_sync[1]};

            if (last_bit) begin
                buttons1 <= ~{shift1[6:0], data_sync[0]};
                buttons2 <= ~{shift2[6:0], data_sync[1]};
            end
        end
    end
endmodule