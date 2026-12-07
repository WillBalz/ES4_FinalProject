module counter (
    input logic clk,
    input logic controller_data,
    output logic [7:0] buttons = 8'd0,
    output logic buttons_valid = 1'd0,
    output logic latch,
    output logic controller_clk
);

    logic [13:0] NEScount;
    logic [22:0] count = 23'd0;
    logic [7:0] shifted;
    logic polling;
    logic data_meta;
    logic data_sync;

    //period is 25ms
    always_ff @(posedge clk) begin
        if (count == 23'd7679999) begin
            count <= 23'd0;
        end else begin
            count <= count + 23'd1;
        end
    end

    assign NEScount = count[22:9];
    assign latch = (NEScount == 14'd0);
    assign polling = (NEScount >= 14'd1) && (NEScount <= 14'd8);
    assign controller_clk = polling && count[8];

    always_ff @(posedge clk) begin
        data_meta <= controller_data;
        data_sync <= data_meta;
    end

    always_ff @(posedge clk) begin 
        buttons_valid <= 1'b0;

        if (latch) begin
            shifted <= 8'd0;
        end else if (polling && (count[8:0] == 9'd255)) begin
            shifted <= {shifted[6:0], data_sync};
            
            if (NEScount == 14'd8) begin
                buttons <= ~{shifted[6:0], data_sync};
                buttons_valid <= 1'b1;
            end
        end
    end
endmodule