module image_buffer (
    input logic clk,
    input logic reset,

    // one stored cell in the 28x28 grid
    // format is {row[4:0], column[4:0]}
    input logic [9:0] read_addr,

    // the requested pixel then appears on the next clock edge
    output logic read_pixel,

    // the action of drawing writes a 1 into one selected cell at a time
    input logic write_enable,
    input logic [9:0] write_addr,

    //low while memory is being cleared 
    // the renderer shouldn't treat its contents as valid until ready because they might not have settled
    output logic ready
);

    // 1024 separate 1-bit entries
    // this requests block RAM.
    // reading is clocked and you can write one address per clock
    // under this format
    (* ram_style = "block" *) logic pixels [0:1023];

    // start by clearing the image when the fpga powers on
    logic clearing = 1'b1; 
    logic [9:0] clear_addr = 0;

    assign ready = !clearing;

    //control clearing operation
    // resetting restarts a counter that visits all 1024 memory bits one at a time, rather than assigning all of them at once
    always_ff @(posedge clk) begin
        if (reset) begin
            clearing <= 1'b1;
            clear_addr <= 0;
        end else if (clearing) begin
            if (clear_addr == 10'd1023)
                clearing <= 1'b0;
            else 
                clear_addr <= clear_addr + 10'd1;
        end
    end

    // reading and writing memory
    always_ff @(posedge clk) begin
        // synchronous: sample read_addr now and then update read_pixel after this edge
        read_pixel <= pixels[read_addr];

        if (clearing) begin
            // clear one entry per clock tick
            pixels[clear_addr] <= 1'b0;
        end else if (write_enable && !reset) begin
            // drawing sets bits and they remain set until next cleared
            pixels[write_addr] <= 1'b1;
        end
    end
endmodule