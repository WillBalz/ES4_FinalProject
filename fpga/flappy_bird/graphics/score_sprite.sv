module score_sprite #(
    // area for one player's game 
    // these are just default values that an instance can override
    parameter int GAME_WIDTH = 316,
    parameter int GAME_HEIGHT = 240
) (
    /* the pixels for this sprite are drawn in local game coords
    so like column = 0 means the left edge of THIS player's 
    game area, no matter where it appears on the monitor */
    input logic [9:0] column, row,

    // bcd = binary-coded decimal like we discussed in class
    // [15:12] thousands, [11:8] hundreds, etc
    input logic [15:0] score_bcd,

    /* 
    panel_on is just for the small score background rectangle
    we obv need these variables so we can render elements
    at the right time for VGA 
    */
    // ink_on is each pixel for the actual font of the digits 
    output logic panel_on, ink_on
);
    /* 
    a localparam is a variable locked inside this module
    and it can't be changed.
    each of the four digit slots for the score take up 8 pixels 
    so all of them take 32 total. 
    we center the score display by subtracting half the total width 
    (16) from the center of the game area: 
    */
    localparam int X = GAME_WIDTH / 2 - 16;

    /*
    the characters of the score are 10 pixels tall
    so to center them vertically we subtract half their height from 
    the center of the game area, same idea as above:
    */
    localparam int Y = GAME_HEIGHT / 2 - 5;

    //coords are measured relative to the digit area's top-left corner
    //see below for assignment
    logic [9:0] dx, dy;

    //one decimal digit is used to draw each of the 4 pixels one by one
    logic [3:0] digit;

    //this is a 3-column by 5-row bitmap 
    // basically a font, and it's defined in the case statement below
    // 3 * 5 = 15 bits, and 1 means draw, 0 means leave background showing
    logic [14:0] glyph;

    // now convert the local game coords to be relative to score box
    // 10'(X) just casts X to a 10 bit value
    // this is relative to score since X and Y are the coords of 
    // top left corner of the score box
    // dx and dy are unsigned, so coords before X and Y can wrap.
    // below there are checks that ensure wrapped values don't render
    assign dx = column - 10'(X);
    assign dy = row - 10'(Y);

    /*
    background panel: keeps 4 pixels of padding around the digit area
    40 px wide, 18 px tall
    */
    assign panel_on =
        column >= X - 4 && column < X + 36 &&
        row >= Y - 4 && row < Y + 14;

    always_comb begin
        /* decide which of the decimal digits covers one column at a time
        within the 32 pixel digit area: 
        remember we adjusted dx and dy to be relative to the score box:
        when dx = 0 to 7 it means dx[4:3] must be 0 and we're in the thousands place
        dx = 8..15 -> dx[4:3] = 1 -> hundreds
        dx = 16..23 -> dx[4:3] = 2 -> tens
        dx = 24..31 -> dx[4:3] = 3 -> ones
        selecting these bits [4:3] effectively integer-divides dx by 8 within the scoreboard range
        then based on that result, we know which bits to pull from score_bcd
        */
        case(dx[4:3])
            0: digit = score_bcd[15:12];
            1: digit = score_bcd[11:8];
            2: digit = score_bcd[7:4];
            default: digit = score_bcd[3:0];
        endcase

        // 5 rows of 3 pixels
        /*
        we now just need to grab the selected digit from the bitmap.
        underscores are only for readability and not logic.
        each digit has 5 rows of 3 bits, top to bottom, shown here.
        the top left bitmap pixel is bit 14 and the bottom right bitmap pixel is bit 0.
        */
        case (digit)
            0: glyph = 15'b111_101_101_101_111;
            1: glyph = 15'b010_110_010_010_111;
            2: glyph = 15'b111_001_111_100_111;
            3: glyph = 15'b111_001_111_001_111;
            4: glyph = 15'b101_101_111_001_001;
            5: glyph = 15'b111_100_111_001_111;
            6: glyph = 15'b111_100_111_101_111;
            7: glyph = 15'b111_001_010_010_010;
            8: glyph = 15'b111_101_111_101_111;
            9: glyph = 15'b111_101_111_001_111;

            // if you SOMEHOW get a number larger than 0-9, draw nothing
            default: glyph = 0;
        endcase

        // this pixel isn't part of a digit by default
        // so we make it zero so it gets re assigned whenever it should be on
        ink_on = 0;

        /*
        check that we're inside digit area, reject all other pixels.
        dx < 32 because 4 digits 8 px each 
        dy < 10 because there are 5 rows of 2 px each per digit
        dx[2:1] varies position within each digit of the scoreboard
        so a digit is 6 visible pixels wide + 2 spacing pixels, and 10 visible pixels tall:
        */
        if (column >= X && row >= Y &&
            dx < 32 && dy < 10 && dx[2:1] < 3) begin

                /*
                dy[3:1] selects bitmap row indices 0..4 with 3 bits each
                selected by dx[2:1] (bitmap column)

                ignoring bit 0 makes the bitmap bit only progress every 2 screen pixels.
                dx increments with every screen pixel, but we wait for it to change by 2 
                to go to the next bitmap bit by ignoring dx[0], making the drawing 2 px wide

                then we can make a bitmap coord into an index with the idea
                bitmapRow * 3 + bitmapColumn. subtract from 14 because the first bitmap 
                pixel is stored at the msb of glyph.
                
                cast to int to allocate more memory before doing arithmetic to not overflow
                */
                ink_on = glyph[14 - (int'(dy[3:1]) * 3 + int'(dx[2:1]))];
        end
    end
endmodule