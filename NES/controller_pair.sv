module controller_pair (
    // clk is 48 MHz nominal clock in top
    // which is significantly faster than clock sent to controllers
    
    // then we have independent data wires data1 and data2 from each controller
    input logic clk, data1, data2,
    
    // however, conveniently, the controllers share latch, clock, power, ground
    output logic latch, controller_clk,

    // button readings
    // held const between polling cycles
    // [7] A
    // [6] B
    // [5] Select
    // [4] Start
    // [3] Up
    // [2] Down
    // [1] Left
    // [0] Right
    // then we invert so 1 = pressed, 0 = released
    output logic [7:0] buttons1 = 0,
    output logic [7:0] buttons2 = 0
);
    // timer for polling
    // this clock will have period 5 ms (24k clock cycles, 18 bits is enough)
    logic [17:0] count = 0;

    // cut the timer into slots of 512, 9 bits
    // at nominal 48 MHz clock, one "slot" has period 10.67 us
    wire [8:0] slot = count[17:9];

    // slots 1 through 8 are used now for reading hte 8 button bits
    // slot 0 is the latch interval, i.e. the time when latch wire is high
    wire polling = (slot >= 1 && slot <= 8);
    // btw a wire just updates whenever its driver changes
    // so not really a variable, but a way to pipe data quickly

    // synchronizers: 
    /*
    the controller signals don't necessarily transition at a safe 
    point relative to the 48 MHz internal fpga clock.

    so the first register samples the external pins when those signals come in.

    the second register samples the first register one clock later

    this reduces the risk of metastability propagating into the logic!
    this gets implemented in a few lines below
    */
    logic [1:0] data_meta = 2'b11;
    logic [1:0] data_sync = 2'b11;

    // one independent shift register per controller 
    logic [7:0] shift1 = 0, shift2 = 0;

    //sample_bit high means capture one SERIAL bit on this clock edge
    // that is, take one bit from the controller's data wire,
    // and shift the earlier bits over
    // we need to do it serially because there's only one data wire 
    // per controller that sends one bit at a time

    // last_bit high means this is the last bit of the 8-bit packet coming from the controller
    logic sample_bit = 0, last_bit = 0;

    // latch is high whenever slot is 0, like we said
    assign latch = (slot == 0);

    // count[8] is 0 during first 256 slot cycles, and 1 during the second 256 cycles
    // because of how we defined count and slot above to be related
    // outside of the slots, polling is false, so controller_clk remains low.
    // again, both controllers see the same pulses
    assign controller_clk = polling && count[8];

    always_ff @(posedge clk) begin
        // poll every 5 ms with the 48 MHz clock
        count <= (count == 18'd239999)
            ? 18'd0 : count + 18'd1;

        // collect the two external data inputs into one 2-bit "vector"
        // data_meta[0] corresponds to controller 1, and the other to the other
        data_meta <= {data2, data1};

        // receives the OLD data_meta value
        // this is the implementation of the second sync stage
        // to avoid metastability
        data_sync <= data_meta;

        // prepare the sample enable one clock before the desired sample
        // remember count[8:0] is the position within the current 512 cycle slot
        // so basically:
        // posedge && and old count[8:0] = 254 -->
        // sample_bit is scheduled to become 1
        // count advances to 255
        // next edge comes in, with old count[8:0] = 255, the 
        // else if (sample_bit) below sees the stored 1
        // and captures the current serial data
        // and then when count advances to 256, controller_clk goes to 1

        // we're just using clocks 254 255 and 256 basically as our triggers for the system of registers. 
        // 0 to 253 nothing happens because we're not polling then
        sample_bit <= polling && count[8:0] == 9'd254;

        // mark the sample in slot 8 as the final sample (in that chunk from the controller)
        // this is also prepared one clock in advance
        last_bit <= (slot == 8) && count[8:0] == 9'd254;

        if (latch) begin
            // clear the temporary registers before a new packet of 8 bits
            // dont clear buttons1 and 2 though because the game should keep seeing
            // the previous button data until new data is available
            shift1 <= 0;
            shift2 <= 0;
        end else if (sample_bit) begin
            // shift the previous bits toward the high end and append newest serial bit at bit 0
            // it concatenates old 7 bits with new 1 bit
            // this shifts in new packets bit by bit
            shift1 <= {shift1[6:0], data_sync[0]};
            shift2 <= {shift2[6:0], data_sync[1]};

            if (last_bit) begin

                // publish complete 8-bit readings
                // shift1 and shift2 still have their old values, because the <= above doesn't assign immediately
                // so we construct the output manually
                // the incoming controllers bits are active low btw so we just NOT them here
                buttons1 <= ~{shift1[6:0], data_sync[0]};
                buttons2 <= ~{shift2[6:0], data_sync[1]};
            end
        end
    end
endmodule