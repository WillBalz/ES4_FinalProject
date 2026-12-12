// font_rom.sv
// courtesy of Evey Slavik
// 12/07/26
// Description: stores the bitmap for the font that is used to display the time
// and then player's name

// This is a font that I selected to display the time and user name
// I downloaded the .ttf file and then encoded the numbers and lower case
// letters

//Edited by Adam Folsom
//Added some standard math signs
//also decided to change the idx decoder to case, easier for one off

module font_rom (
    input logic [6:0] ch, // the smaller "channel" that a glyph is in
    input logic [3:0] row,
    output logic [15:0] bits
);
// Compact glyph index: 0-9 = digits, 10-35 = a-z, 63 = blank
    logic [5:0] idx;


    always_comb begin
        if (ch >= 7'd48 && ch <= 7'd57) idx = 6'(ch - 7'd48);
        else if (ch >= 7'd97 && ch <= 7'd122) idx = 6'(ch - 7'd97 + 7'd10);
        else if (ch >= 7'd65 && ch <= 7'd90) idx = 6'(ch - 7'd65 + 7'd10);

        //Math Symbols
        else if (ch >= 7'd40 && ch <= 7'd43) idx = 6'(ch - 7'd40 + 7'd36); //()*+ 36-39
        else if (ch == 7'('1)) idx = 6'd40; //integral sign idx= 40, ascii 1111111
        else if (ch == 7'd45) idx = 6'd41; // - idx = 41 players
        else if (ch == 7'd47) idx = 6'd42; // "/" becomes fraction bar idx = 42
        else if (ch == 7'd61) idx = 6'd43; // '='
        else if (ch == 7'd94) idx = 6'd44; // '^'
        else if (ch == 7'd124) idx = 6'd45; // '|'
        else if (ch == 7'd91) idx = 6'd46; // '['
        else if (ch == 7'd93) idx = 6'd47; // ']'
        else if (ch == 7'd46) idx = 6'd48; // '.'
        else if (ch == 7'd26) idx = 6'd49; // square root
        else if (ch == 7'd27) idx = 6'd50; // pi
        else if (ch == 7'd28) idx = 6'd51; // infinity
        else idx = 6'd63;
    end

// all of the numbers and lowercase letters are encoded
// to make more compact can change to just the numbers later on
    always_comb begin
        case ({idx, row}) //16 * idx + row
            10'd2: bits = 16'h07e0; // '0' row 2
            10'd3: bits = 16'h0ff0; // '0' row 3
            10'd4: bits = 16'h1c38; // '0' row 4
            10'd5: bits = 16'h1818; // '0' row 5
            10'd6: bits = 16'h1878; // '0' row 6
            10'd7: bits = 16'h18f8; // '0' row 7
            10'd8: bits = 16'h19d8; // '0' row 8
            10'd9: bits = 16'h1b98; // '0' row 9
            10'd10: bits = 16'h1f18; // '0' row 10
            10'd11: bits = 16'h1e18; // '0' row 11
            10'd12: bits = 16'h1818; // '0' row 12
            10'd13: bits = 16'h1c38; // '0' row 13
            10'd14: bits = 16'h0ff0; // '0' row 14
            10'd15: bits = 16'h07e0; // '0' row 15
            10'd18: bits = 16'h0180; // '1' row 2
            10'd19: bits = 16'h0380; // '1' row 3
            10'd20: bits = 16'h0780; // '1' row 4
            10'd21: bits = 16'h0780; // '1' row 5
            10'd22: bits = 16'h0180; // '1' row 6
            10'd23: bits = 16'h0180; // '1' row 7
            10'd24: bits = 16'h0180; // '1' row 8
            10'd25: bits = 16'h0180; // '1' row 9
            10'd26: bits = 16'h0180; // '1' row 10
            10'd27: bits = 16'h0180; // '1' row 11
            10'd28: bits = 16'h0180; // '1' row 12
            10'd29: bits = 16'h0180; // '1' row 13
            10'd30: bits = 16'h07e0; // '1' row 14
            10'd31: bits = 16'h07e0; // '1' row 15
            10'd34: bits = 16'h07e0; // '2' row 2
            10'd35: bits = 16'h0ff0; // '2' row 3
            10'd36: bits = 16'h1c38; // '2' row 4
            10'd37: bits = 16'h1818; // '2' row 5
            10'd38: bits = 16'h0018; // '2' row 6
            10'd39: bits = 16'h0038; // '2' row 7
            10'd40: bits = 16'h07f0; // '2' row 8
            10'd41: bits = 16'h0fe0; // '2' row 9
            10'd42: bits = 16'h1c00; // '2' row 10
            10'd43: bits = 16'h1800; // '2' row 11
            10'd44: bits = 16'h1800; // '2' row 12
            10'd45: bits = 16'h1800; // '2' row 13
            10'd46: bits = 16'h1ff8; // '2' row 14
            10'd47: bits = 16'h1ff8; // '2' row 15
            10'd50: bits = 16'h07e0; // '3' row 2
            10'd51: bits = 16'h0ff0; // '3' row 3
            10'd52: bits = 16'h1c38; // '3' row 4
            10'd53: bits = 16'h1818; // '3' row 5
            10'd54: bits = 16'h0018; // '3' row 6
            10'd55: bits = 16'h0038; // '3' row 7
            10'd56: bits = 16'h01f0; // '3' row 8
            10'd57: bits = 16'h01f0; // '3' row 9
            10'd58: bits = 16'h0038; // '3' row 10
            10'd59: bits = 16'h0018; // '3' row 11
            10'd60: bits = 16'h1818; // '3' row 12
            10'd61: bits = 16'h1c38; // '3' row 13
            10'd62: bits = 16'h0ff0; // '3' row 14
            10'd63: bits = 16'h07e0; // '3' row 15
            10'd66: bits = 16'h0060; // '4' row 2
            10'd67: bits = 16'h00e0; // '4' row 3
            10'd68: bits = 16'h01e0; // '4' row 4
            10'd69: bits = 16'h03e0; // '4' row 5
            10'd70: bits = 16'h0760; // '4' row 6
            10'd71: bits = 16'h0e60; // '4' row 7
            10'd72: bits = 16'h1c60; // '4' row 8
            10'd73: bits = 16'h1860; // '4' row 9
            10'd74: bits = 16'h1ff8; // '4' row 10
            10'd75: bits = 16'h1ff8; // '4' row 11
            10'd76: bits = 16'h0060; // '4' row 12
            10'd77: bits = 16'h0060; // '4' row 13
            10'd78: bits = 16'h0060; // '4' row 14
            10'd79: bits = 16'h0060; // '4' row 15
            10'd82: bits = 16'h1ff8; // '5' row 2
            10'd83: bits = 16'h1ff8; // '5' row 3
            10'd84: bits = 16'h1800; // '5' row 4
            10'd85: bits = 16'h1800; // '5' row 5
            10'd86: bits = 16'h1fe0; // '5' row 6
            10'd87: bits = 16'h1ff0; // '5' row 7
            10'd88: bits = 16'h0038; // '5' row 8
            10'd89: bits = 16'h0018; // '5' row 9
            10'd90: bits = 16'h0018; // '5' row 10
            10'd91: bits = 16'h0018; // '5' row 11
            10'd92: bits = 16'h1818; // '5' row 12
            10'd93: bits = 16'h1c38; // '5' row 13
            10'd94: bits = 16'h0ff0; // '5' row 14
            10'd95: bits = 16'h07e0; // '5' row 15
            10'd98: bits = 16'h07e0; // '6' row 2
            10'd99: bits = 16'h0ff0; // '6' row 3
            10'd100: bits = 16'h1c38; // '6' row 4
            10'd101: bits = 16'h1818; // '6' row 5
            10'd102: bits = 16'h1800; // '6' row 6
            10'd103: bits = 16'h1800; // '6' row 7
            10'd104: bits = 16'h1fe0; // '6' row 8
            10'd105: bits = 16'h1ff0; // '6' row 9
            10'd106: bits = 16'h1838; // '6' row 10
            10'd107: bits = 16'h1818; // '6' row 11
            10'd108: bits = 16'h1818; // '6' row 12
            10'd109: bits = 16'h1c38; // '6' row 13
            10'd110: bits = 16'h0ff0; // '6' row 14
            10'd111: bits = 16'h07e0; // '6' row 15
            10'd114: bits = 16'h1ff8; // '7' row 2
            10'd115: bits = 16'h1ff8; // '7' row 3
            10'd116: bits = 16'h0018; // '7' row 4
            10'd117: bits = 16'h0018; // '7' row 5
            10'd118: bits = 16'h0038; // '7' row 6
            10'd119: bits = 16'h0070; // '7' row 7
            10'd120: bits = 16'h00e0; // '7' row 8
            10'd121: bits = 16'h01c0; // '7' row 9
            10'd122: bits = 16'h0180; // '7' row 10
            10'd123: bits = 16'h0180; // '7' row 11
            10'd124: bits = 16'h0180; // '7' row 12
            10'd125: bits = 16'h0180; // '7' row 13
            10'd126: bits = 16'h0180; // '7' row 14
            10'd127: bits = 16'h0180; // '7' row 15
            10'd130: bits = 16'h07e0; // '8' row 2
            10'd131: bits = 16'h0ff0; // '8' row 3
            10'd132: bits = 16'h1c38; // '8' row 4
            10'd133: bits = 16'h1818; // '8' row 5
            10'd134: bits = 16'h1818; // '8' row 6
            10'd135: bits = 16'h1c38; // '8' row 7
            10'd136: bits = 16'h0ff0; // '8' row 8
            10'd137: bits = 16'h0ff0; // '8' row 9
            10'd138: bits = 16'h1c38; // '8' row 10
            10'd139: bits = 16'h1818; // '8' row 11
            10'd140: bits = 16'h1818; // '8' row 12
            10'd141: bits = 16'h1c38; // '8' row 13
            10'd142: bits = 16'h0ff0; // '8' row 14
            10'd143: bits = 16'h07e0; // '8' row 15
            10'd146: bits = 16'h07e0; // '9' row 2
            10'd147: bits = 16'h0ff0; // '9' row 3
            10'd148: bits = 16'h1c38; // '9' row 4
            10'd149: bits = 16'h1818; // '9' row 5
            10'd150: bits = 16'h1818; // '9' row 6
            10'd151: bits = 16'h1c18; // '9' row 7
            10'd152: bits = 16'h0ff8; // '9' row 8
            10'd153: bits = 16'h07f8; // '9' row 9
            10'd154: bits = 16'h0018; // '9' row 10
            10'd155: bits = 16'h0018; // '9' row 11
            10'd156: bits = 16'h1818; // '9' row 12
            10'd157: bits = 16'h1c38; // '9' row 13
            10'd158: bits = 16'h0ff0; // '9' row 14
            10'd159: bits = 16'h07e0; // '9' row 15
            10'd164: bits = 16'h07e0; // 'a' row 4
            10'd165: bits = 16'h07f0; // 'a' row 5
            10'd166: bits = 16'h0038; // 'a' row 6
            10'd167: bits = 16'h0018; // 'a' row 7
            10'd168: bits = 16'h07d8; // 'a' row 8
            10'd169: bits = 16'h0ff8; // 'a' row 9
            10'd170: bits = 16'h1c38; // 'a' row 10
            10'd171: bits = 16'h1818; // 'a' row 11
            10'd172: bits = 16'h1818; // 'a' row 12
            10'd173: bits = 16'h1c38; // 'a' row 13
            10'd174: bits = 16'h0ff8; // 'a' row 14
            10'd175: bits = 16'h07d8; // 'a' row 15
            10'd178: bits = 16'h1800; // 'b' row 2
            10'd179: bits = 16'h1800; // 'b' row 3
            10'd180: bits = 16'h1800; // 'b' row 4
            10'd181: bits = 16'h19c0; // 'b' row 5
            10'd182: bits = 16'h1be0; // 'b' row 6
            10'd183: bits = 16'h1f70; // 'b' row 7
            10'd184: bits = 16'h1e38; // 'b' row 8
            10'd185: bits = 16'h1c18; // 'b' row 9
            10'd186: bits = 16'h1c18; // 'b' row 10
            10'd187: bits = 16'h1c18; // 'b' row 11
            10'd188: bits = 16'h1e38; // 'b' row 12
            10'd189: bits = 16'h1f70; // 'b' row 13
            10'd190: bits = 16'h1be0; // 'b' row 14
            10'd191: bits = 16'h19c0; // 'b' row 15
            10'd197: bits = 16'h07e0; // 'c' row 5
            10'd198: bits = 16'h0ff0; // 'c' row 6
            10'd199: bits = 16'h1c38; // 'c' row 7
            10'd200: bits = 16'h1818; // 'c' row 8
            10'd201: bits = 16'h1800; // 'c' row 9
            10'd202: bits = 16'h1800; // 'c' row 10
            10'd203: bits = 16'h1800; // 'c' row 11
            10'd204: bits = 16'h1818; // 'c' row 12
            10'd205: bits = 16'h1c38; // 'c' row 13
            10'd206: bits = 16'h0ff0; // 'c' row 14
            10'd207: bits = 16'h07e0; // 'c' row 15
            10'd210: bits = 16'h0018; // 'd' row 2
            10'd211: bits = 16'h0018; // 'd' row 3
            10'd212: bits = 16'h0018; // 'd' row 4
            10'd213: bits = 16'h0398; // 'd' row 5
            10'd214: bits = 16'h07d8; // 'd' row 6
            10'd215: bits = 16'h0ef8; // 'd' row 7
            10'd216: bits = 16'h1c78; // 'd' row 8
            10'd217: bits = 16'h1838; // 'd' row 9
            10'd218: bits = 16'h1838; // 'd' row 10
            10'd219: bits = 16'h1838; // 'd' row 11
            10'd220: bits = 16'h1c78; // 'd' row 12
            10'd221: bits = 16'h0ef8; // 'd' row 13
            10'd222: bits = 16'h07d8; // 'd' row 14
            10'd223: bits = 16'h0398; // 'd' row 15
            10'd229: bits = 16'h07e0; // 'e' row 5
            10'd230: bits = 16'h0ff0; // 'e' row 6
            10'd231: bits = 16'h1c38; // 'e' row 7
            10'd232: bits = 16'h1818; // 'e' row 8
            10'd233: bits = 16'h1ff8; // 'e' row 9
            10'd234: bits = 16'h1ff0; // 'e' row 10
            10'd235: bits = 16'h1800; // 'e' row 11
            10'd236: bits = 16'h1800; // 'e' row 12
            10'd237: bits = 16'h1c38; // 'e' row 13
            10'd238: bits = 16'h0ff0; // 'e' row 14
            10'd239: bits = 16'h07e0; // 'e' row 15
            10'd242: bits = 16'h00f0; // 'f' row 2
            10'd243: bits = 16'h01f0; // 'f' row 3
            10'd244: bits = 16'h0180; // 'f' row 4
            10'd245: bits = 16'h0ff0; // 'f' row 5
            10'd246: bits = 16'h0ff0; // 'f' row 6
            10'd247: bits = 16'h0180; // 'f' row 7
            10'd248: bits = 16'h0180; // 'f' row 8
            10'd249: bits = 16'h0180; // 'f' row 9
            10'd250: bits = 16'h0180; // 'f' row 10
            10'd251: bits = 16'h0180; // 'f' row 11
            10'd252: bits = 16'h0180; // 'f' row 12
            10'd253: bits = 16'h0180; // 'f' row 13
            10'd254: bits = 16'h0180; // 'f' row 14
            10'd255: bits = 16'h0180; // 'f' row 15
            10'd260: bits = 16'h07e0; // 'g' row 4
            10'd261: bits = 16'h0ff0; // 'g' row 5
            10'd262: bits = 16'h1c38; // 'g' row 6
            10'd263: bits = 16'h1818; // 'g' row 7
            10'd264: bits = 16'h1c38; // 'g' row 8
            10'd265: bits = 16'h0ff8; // 'g' row 9
            10'd266: bits = 16'h07d8; // 'g' row 10
            10'd267: bits = 16'h0018; // 'g' row 11
            10'd268: bits = 16'h0018; // 'g' row 12
            10'd269: bits = 16'h0c38; // 'g' row 13
            10'd270: bits = 16'h0ff0; // 'g' row 14
            10'd271: bits = 16'h07e0; // 'g' row 15
            10'd274: bits = 16'h1800; // 'h' row 2
            10'd275: bits = 16'h1800; // 'h' row 3
            10'd276: bits = 16'h1800; // 'h' row 4
            10'd277: bits = 16'h19c0; // 'h' row 5
            10'd278: bits = 16'h1be0; // 'h' row 6
            10'd279: bits = 16'h1f70; // 'h' row 7
            10'd280: bits = 16'h1e38; // 'h' row 8
            10'd281: bits = 16'h1c18; // 'h' row 9
            10'd282: bits = 16'h1818; // 'h' row 10
            10'd283: bits = 16'h1818; // 'h' row 11
            10'd284: bits = 16'h1818; // 'h' row 12
            10'd285: bits = 16'h1818; // 'h' row 13
            10'd286: bits = 16'h1818; // 'h' row 14
            10'd287: bits = 16'h1818; // 'h' row 15
            10'd291: bits = 16'h0180; // 'i' row 3
            10'd292: bits = 16'h0180; // 'i' row 4
            10'd295: bits = 16'h0780; // 'i' row 7
            10'd296: bits = 16'h0780; // 'i' row 8
            10'd297: bits = 16'h0180; // 'i' row 9
            10'd298: bits = 16'h0180; // 'i' row 10
            10'd299: bits = 16'h0180; // 'i' row 11
            10'd300: bits = 16'h0180; // 'i' row 12
            10'd301: bits = 16'h01c0; // 'i' row 13
            10'd302: bits = 16'h00e0; // 'i' row 14
            10'd303: bits = 16'h0060; // 'i' row 15
            10'd305: bits = 16'h0060; // 'j' row 1
            10'd306: bits = 16'h0060; // 'j' row 2
            10'd309: bits = 16'h01e0; // 'j' row 5
            10'd310: bits = 16'h01e0; // 'j' row 6
            10'd311: bits = 16'h0060; // 'j' row 7
            10'd312: bits = 16'h0060; // 'j' row 8
            10'd313: bits = 16'h0060; // 'j' row 9
            10'd314: bits = 16'h0060; // 'j' row 10
            10'd315: bits = 16'h0060; // 'j' row 11
            10'd316: bits = 16'h0060; // 'j' row 12
            10'd317: bits = 16'h00e0; // 'j' row 13
            10'd318: bits = 16'h07c0; // 'j' row 14
            10'd319: bits = 16'h0780; // 'j' row 15
            10'd322: bits = 16'h1800; // 'k' row 2
            10'd323: bits = 16'h1800; // 'k' row 3
            10'd324: bits = 16'h1800; // 'k' row 4
            10'd325: bits = 16'h1818; // 'k' row 5
            10'd326: bits = 16'h1838; // 'k' row 6
            10'd327: bits = 16'h1870; // 'k' row 7
            10'd328: bits = 16'h18e0; // 'k' row 8
            10'd329: bits = 16'h19c0; // 'k' row 9
            10'd330: bits = 16'h1b80; // 'k' row 10
            10'd331: bits = 16'h1fc0; // 'k' row 11
            10'd332: bits = 16'h1ee0; // 'k' row 12
            10'd333: bits = 16'h1c70; // 'k' row 13
            10'd334: bits = 16'h1838; // 'k' row 14
            10'd335: bits = 16'h1818; // 'k' row 15
            10'd338: bits = 16'h0180; // 'l' row 2
            10'd339: bits = 16'h0180; // 'l' row 3
            10'd340: bits = 16'h0180; // 'l' row 4
            10'd341: bits = 16'h0180; // 'l' row 5
            10'd342: bits = 16'h0180; // 'l' row 6
            10'd343: bits = 16'h0180; // 'l' row 7
            10'd344: bits = 16'h0180; // 'l' row 8
            10'd345: bits = 16'h0180; // 'l' row 9
            10'd346: bits = 16'h0180; // 'l' row 10
            10'd347: bits = 16'h0180; // 'l' row 11
            10'd348: bits = 16'h0180; // 'l' row 12
            10'd349: bits = 16'h0180; // 'l' row 13
            10'd350: bits = 16'h0180; // 'l' row 14
            10'd351: bits = 16'h0180; // 'l' row 15
            10'd357: bits = 16'h1be0; // 'm' row 5
            10'd358: bits = 16'h1ff0; // 'm' row 6
            10'd359: bits = 16'h1db8; // 'm' row 7
            10'd360: bits = 16'h1998; // 'm' row 8
            10'd361: bits = 16'h1998; // 'm' row 9
            10'd362: bits = 16'h1998; // 'm' row 10
            10'd363: bits = 16'h1998; // 'm' row 11
            10'd364: bits = 16'h1998; // 'm' row 12
            10'd365: bits = 16'h1998; // 'm' row 13
            10'd366: bits = 16'h1998; // 'm' row 14
            10'd367: bits = 16'h1998; // 'm' row 15
            10'd373: bits = 16'h1be0; // 'n' row 5
            10'd374: bits = 16'h1ff0; // 'n' row 6
            10'd375: bits = 16'h1c38; // 'n' row 7
            10'd376: bits = 16'h1818; // 'n' row 8
            10'd377: bits = 16'h1818; // 'n' row 9
            10'd378: bits = 16'h1818; // 'n' row 10
            10'd379: bits = 16'h1818; // 'n' row 11
            10'd380: bits = 16'h1818; // 'n' row 12
            10'd381: bits = 16'h1818; // 'n' row 13
            10'd382: bits = 16'h1818; // 'n' row 14
            10'd383: bits = 16'h1818; // 'n' row 15
            10'd389: bits = 16'h07e0; // 'o' row 5
            10'd390: bits = 16'h0ff0; // 'o' row 6
            10'd391: bits = 16'h1c38; // 'o' row 7
            10'd392: bits = 16'h1818; // 'o' row 8
            10'd393: bits = 16'h1818; // 'o' row 9
            10'd394: bits = 16'h1818; // 'o' row 10
            10'd395: bits = 16'h1818; // 'o' row 11
            10'd396: bits = 16'h1818; // 'o' row 12
            10'd397: bits = 16'h1c38; // 'o' row 13
            10'd398: bits = 16'h0ff0; // 'o' row 14
            10'd399: bits = 16'h07e0; // 'o' row 15
            10'd404: bits = 16'h1be0; // 'p' row 4
            10'd405: bits = 16'h1ff0; // 'p' row 5
            10'd406: bits = 16'h1e38; // 'p' row 6
            10'd407: bits = 16'h1c18; // 'p' row 7
            10'd408: bits = 16'h1c18; // 'p' row 8
            10'd409: bits = 16'h1c18; // 'p' row 9
            10'd410: bits = 16'h1e38; // 'p' row 10
            10'd411: bits = 16'h1ff0; // 'p' row 11
            10'd412: bits = 16'h1be0; // 'p' row 12
            10'd413: bits = 16'h1800; // 'p' row 13
            10'd414: bits = 16'h1800; // 'p' row 14
            10'd415: bits = 16'h1800; // 'p' row 15
            10'd420: bits = 16'h07d8; // 'q' row 4
            10'd421: bits = 16'h0ff8; // 'q' row 5
            10'd422: bits = 16'h1c78; // 'q' row 6
            10'd423: bits = 16'h1838; // 'q' row 7
            10'd424: bits = 16'h1838; // 'q' row 8
            10'd425: bits = 16'h1838; // 'q' row 9
            10'd426: bits = 16'h1c78; // 'q' row 10
            10'd427: bits = 16'h0ff8; // 'q' row 11
            10'd428: bits = 16'h07b8; // 'q' row 12
            10'd429: bits = 16'h0018; // 'q' row 13
            10'd430: bits = 16'h0018; // 'q' row 14
            10'd431: bits = 16'h0018; // 'q' row 15
            10'd437: bits = 16'h19e0; // 'r' row 5
            10'd438: bits = 16'h1bf0; // 'r' row 6
            10'd439: bits = 16'h1f38; // 'r' row 7
            10'd440: bits = 16'h1e18; // 'r' row 8
            10'd441: bits = 16'h1c00; // 'r' row 9
            10'd442: bits = 16'h1800; // 'r' row 10
            10'd443: bits = 16'h1800; // 'r' row 11
            10'd444: bits = 16'h1800; // 'r' row 12
            10'd445: bits = 16'h1800; // 'r' row 13
            10'd446: bits = 16'h1800; // 'r' row 14
            10'd447: bits = 16'h1800; // 'r' row 15
            10'd453: bits = 16'h07e0; // 's' row 5
            10'd454: bits = 16'h0ff0; // 's' row 6
            10'd455: bits = 16'h1c38; // 's' row 7
            10'd456: bits = 16'h1c18; // 's' row 8
            10'd457: bits = 16'h0f80; // 's' row 9
            10'd458: bits = 16'h03e0; // 's' row 10
            10'd459: bits = 16'h00f0; // 's' row 11
            10'd460: bits = 16'h1838; // 's' row 12
            10'd461: bits = 16'h1c38; // 's' row 13
            10'd462: bits = 16'h0ff0; // 's' row 14
            10'd463: bits = 16'h07e0; // 's' row 15
            10'd466: bits = 16'h0180; // 't' row 2
            10'd467: bits = 16'h0180; // 't' row 3
            10'd468: bits = 16'h0180; // 't' row 4
            10'd469: bits = 16'h07e0; // 't' row 5
            10'd470: bits = 16'h07e0; // 't' row 6
            10'd471: bits = 16'h0180; // 't' row 7
            10'd472: bits = 16'h0180; // 't' row 8
            10'd473: bits = 16'h0180; // 't' row 9
            10'd474: bits = 16'h0180; // 't' row 10
            10'd475: bits = 16'h0180; // 't' row 11
            10'd476: bits = 16'h0180; // 't' row 12
            10'd477: bits = 16'h01c0; // 't' row 13
            10'd478: bits = 16'h00e0; // 't' row 14
            10'd479: bits = 16'h0060; // 't' row 15
            10'd485: bits = 16'h1818; // 'u' row 5
            10'd486: bits = 16'h1818; // 'u' row 6
            10'd487: bits = 16'h1818; // 'u' row 7
            10'd488: bits = 16'h1818; // 'u' row 8
            10'd489: bits = 16'h1818; // 'u' row 9
            10'd490: bits = 16'h1818; // 'u' row 10
            10'd491: bits = 16'h1818; // 'u' row 11
            10'd492: bits = 16'h1818; // 'u' row 12
            10'd493: bits = 16'h1c38; // 'u' row 13
            10'd494: bits = 16'h0ff0; // 'u' row 14
            10'd495: bits = 16'h07e0; // 'u' row 15
            10'd501: bits = 16'h1818; // 'v' row 5
            10'd502: bits = 16'h1818; // 'v' row 6
            10'd503: bits = 16'h1818; // 'v' row 7
            10'd504: bits = 16'h1818; // 'v' row 8
            10'd505: bits = 16'h1818; // 'v' row 9
            10'd506: bits = 16'h1818; // 'v' row 10
            10'd507: bits = 16'h1c38; // 'v' row 11
            10'd508: bits = 16'h0e70; // 'v' row 12
            10'd509: bits = 16'h07e0; // 'v' row 13
            10'd510: bits = 16'h03c0; // 'v' row 14
            10'd511: bits = 16'h0180; // 'v' row 15
            10'd517: bits = 16'h1818; // 'w' row 5
            10'd518: bits = 16'h1818; // 'w' row 6
            10'd519: bits = 16'h1818; // 'w' row 7
            10'd520: bits = 16'h1818; // 'w' row 8
            10'd521: bits = 16'h1998; // 'w' row 9
            10'd522: bits = 16'h1998; // 'w' row 10
            10'd523: bits = 16'h1998; // 'w' row 11
            10'd524: bits = 16'h1998; // 'w' row 12
            10'd525: bits = 16'h1db8; // 'w' row 13
            10'd526: bits = 16'h0ff0; // 'w' row 14
            10'd527: bits = 16'h0660; // 'w' row 15
            10'd533: bits = 16'h1818; // 'x' row 5
            10'd534: bits = 16'h1c38; // 'x' row 6
            10'd535: bits = 16'h0e70; // 'x' row 7
            10'd536: bits = 16'h07e0; // 'x' row 8
            10'd537: bits = 16'h03c0; // 'x' row 9
            10'd538: bits = 16'h0180; // 'x' row 10
            10'd539: bits = 16'h03c0; // 'x' row 11
            10'd540: bits = 16'h07e0; // 'x' row 12
            10'd541: bits = 16'h0e70; // 'x' row 13
            10'd542: bits = 16'h1c38; // 'x' row 14
            10'd543: bits = 16'h1818; // 'x' row 15
            10'd548: bits = 16'h1818; // 'y' row 4
            10'd549: bits = 16'h1818; // 'y' row 5
            10'd550: bits = 16'h1838; // 'y' row 6
            10'd551: bits = 16'h1838; // 'y' row 7
            10'd552: bits = 16'h1878; // 'y' row 8
            10'd553: bits = 16'h1cf8; // 'y' row 9
            10'd554: bits = 16'h0fd8; // 'y' row 10
            10'd555: bits = 16'h0798; // 'y' row 11
            10'd556: bits = 16'h0018; // 'y' row 12
            10'd557: bits = 16'h0038; // 'y' row 13
            10'd558: bits = 16'h07f0; // 'y' row 14
            10'd559: bits = 16'h07e0; // 'y' row 15
            10'd565: bits = 16'h1ff8; // 'z' row 5
            10'd566: bits = 16'h1ff8; // 'z' row 6
            10'd567: bits = 16'h0038; // 'z' row 7
            10'd568: bits = 16'h0070; // 'z' row 8
            10'd569: bits = 16'h00e0; // 'z' row 9
            10'd570: bits = 16'h01c0; // 'z' row 10
            10'd571: bits = 16'h0380; // 'z' row 11
            10'd572: bits = 16'h0700; // 'z' row 12
            10'd573: bits = 16'h0e00; // 'z' row 13
            10'd574: bits = 16'h1ff8; // 'z' row 14
            10'd575: bits = 16'h1ff8; // 'z' row 15
            //Start of Adam's math symbols
            // '(' : idx 36, addr 576-591
            10'd576: bits = 16'h0000; // '(' row 0
            10'd577: bits = 16'h0000; // '(' row 1
            10'd578: bits = 16'h0060; // '(' row 2
            10'd579: bits = 16'h00c0; // '(' row 3
            10'd580: bits = 16'h0180; // '(' row 4
            10'd581: bits = 16'h0180; // '(' row 5
            10'd582: bits = 16'h0300; // '(' row 6
            10'd583: bits = 16'h0300; // '(' row 7
            10'd584: bits = 16'h0300; // '(' row 8
            10'd585: bits = 16'h0300; // '(' row 9
            10'd586: bits = 16'h0300; // '(' row 10
            10'd587: bits = 16'h0300; // '(' row 11
            10'd588: bits = 16'h0180; // '(' row 12
            10'd589: bits = 16'h0180; // '(' row 13
            10'd590: bits = 16'h00c0; // '(' row 14
            10'd591: bits = 16'h0060; // '(' row 15
            // ')' : idx 37, addr 592-607
            10'd592: bits = 16'h0000; // ')' row 0
            10'd593: bits = 16'h0000; // ')' row 1
            10'd594: bits = 16'h0600; // ')' row 2
            10'd595: bits = 16'h0300; // ')' row 3
            10'd596: bits = 16'h0180; // ')' row 4
            10'd597: bits = 16'h0180; // ')' row 5
            10'd598: bits = 16'h00c0; // ')' row 6
            10'd599: bits = 16'h00c0; // ')' row 7
            10'd600: bits = 16'h00c0; // ')' row 8
            10'd601: bits = 16'h00c0; // ')' row 9
            10'd602: bits = 16'h00c0; // ')' row 10
            10'd603: bits = 16'h00c0; // ')' row 11
            10'd604: bits = 16'h0180; // ')' row 12
            10'd605: bits = 16'h0180; // ')' row 13
            10'd606: bits = 16'h0300; // ')' row 14
            10'd607: bits = 16'h0600; // ')' row 15
            // '*' : idx 38, addr 608-623
            10'd608: bits = 16'h0000; // '*' row 0
            10'd609: bits = 16'h0000; // '*' row 1
            10'd610: bits = 16'h0000; // '*' row 2
            10'd611: bits = 16'h0000; // '*' row 3
            10'd612: bits = 16'h0000; // '*' row 4
            10'd613: bits = 16'h0180; // '*' row 5
            10'd614: bits = 16'h0180; // '*' row 6
            10'd615: bits = 16'h1998; // '*' row 7
            10'd616: bits = 16'h1998; // '*' row 8
            10'd617: bits = 16'h07e0; // '*' row 9
            10'd618: bits = 16'h07e0; // '*' row 10
            10'd619: bits = 16'h1998; // '*' row 11
            10'd620: bits = 16'h1998; // '*' row 12
            10'd621: bits = 16'h0180; // '*' row 13
            10'd622: bits = 16'h0180; // '*' row 14
            10'd623: bits = 16'h0000; // '*' row 15
            // '+' : idx 39, addr 624-639
            10'd624: bits = 16'h0000; // '+' row 0
            10'd625: bits = 16'h0000; // '+' row 1
            10'd626: bits = 16'h0000; // '+' row 2
            10'd627: bits = 16'h0000; // '+' row 3
            10'd628: bits = 16'h0000; // '+' row 4
            10'd629: bits = 16'h0180; // '+' row 5
            10'd630: bits = 16'h0180; // '+' row 6
            10'd631: bits = 16'h0180; // '+' row 7
            10'd632: bits = 16'h0180; // '+' row 8
            10'd633: bits = 16'h1ff8; // '+' row 9
            10'd634: bits = 16'h1ff8; // '+' row 10
            10'd635: bits = 16'h0180; // '+' row 11
            10'd636: bits = 16'h0180; // '+' row 12
            10'd637: bits = 16'h0180; // '+' row 13
            10'd638: bits = 16'h0180; // '+' row 14
            10'd639: bits = 16'h0000; // '+' row 15
            // integral : idx 40, addr 640-655
            10'd640: bits = 16'h0070; // integral row 0
            10'd641: bits = 16'h00d8; // integral row 1
            10'd642: bits = 16'h00c0; // integral row 2
            10'd643: bits = 16'h0180; // integral row 3
            10'd644: bits = 16'h0180; // integral row 4
            10'd645: bits = 16'h0180; // integral row 5
            10'd646: bits = 16'h0180; // integral row 6
            10'd647: bits = 16'h0180; // integral row 7
            10'd648: bits = 16'h0180; // integral row 8
            10'd649: bits = 16'h0180; // integral row 9
            10'd650: bits = 16'h0180; // integral row 10
            10'd651: bits = 16'h0180; // integral row 11
            10'd652: bits = 16'h0180; // integral row 12
            10'd653: bits = 16'h0300; // integral row 13
            10'd654: bits = 16'h1b00; // integral row 14
            10'd655: bits = 16'h0e00; // integral row 15
            // - : idx 41, '-' ch 45, addr 656-671
            10'd665: bits = 16'h1ff8; // '-' row 9
            10'd666: bits = 16'h1ff8; // '-' row 10
            // Inline division uses a slash, rather than a fraction bar.
            10'd674: bits = 16'h0030;
            10'd675: bits = 16'h0060;
            10'd676: bits = 16'h0060;
            10'd677: bits = 16'h00c0;
            10'd678: bits = 16'h0180;
            10'd679: bits = 16'h0180;
            10'd680: bits = 16'h0300;
            10'd681: bits = 16'h0600;
            10'd682: bits = 16'h0600;
            10'd683: bits = 16'h0c00;
            10'd684: bits = 16'h1800;
            10'd685: bits = 16'h1800;
            10'd686: bits = 16'h3000;
            // = : idx 43, '=' ch 61, addr 688-703
            10'd695: bits = 16'h1ff8; // = row 7
            10'd696: bits = 16'h1ff8; // = row 8
            10'd699: bits = 16'h1ff8; // = row 11
            10'd700: bits = 16'h1ff8; // = row 12
            // ^ : idx 44, '^' ch 94, addr 704-719
            10'd706: bits = 16'h0180; // ^ row 2
            10'd707: bits = 16'h03c0; // ^ row 3
            10'd708: bits = 16'h0660; // ^ row 4
            10'd709: bits = 16'h0c30; // ^ row 5
            10'd710: bits = 16'h1818; // ^ row 6
            // | : idx 45, '|' ch 124, addr 720-735
            10'd720: bits = 16'h0180; // | row 0
            10'd721: bits = 16'h0180; // | row 1
            10'd722: bits = 16'h0180; // | row 2
            10'd723: bits = 16'h0180; // | row 3
            10'd724: bits = 16'h0180; // | row 4
            10'd725: bits = 16'h0180; // | row 5
            10'd726: bits = 16'h0180; // | row 6
            10'd727: bits = 16'h0180; // | row 7
            10'd728: bits = 16'h0180; // | row 8
            10'd729: bits = 16'h0180; // | row 9
            10'd730: bits = 16'h0180; // | row 10
            10'd731: bits = 16'h0180; // | row 11
            10'd732: bits = 16'h0180; // | row 12
            10'd733: bits = 16'h0180; // | row 13
            10'd734: bits = 16'h0180; // | row 14
            10'd735: bits = 16'h0180; // | row 15
            // [ : idx 46, '[' ch 91, addr 736-751
            10'd738: bits = 16'h03e0; // [ row 2
            10'd739: bits = 16'h03e0; // [ row 3
            10'd740: bits = 16'h0300; // [ row 4
            10'd741: bits = 16'h0300; // [ row 5
            10'd742: bits = 16'h0300; // [ row 6
            10'd743: bits = 16'h0300; // [ row 7
            10'd744: bits = 16'h0300; // [ row 8
            10'd745: bits = 16'h0300; // [ row 9
            10'd746: bits = 16'h0300; // [ row 10
            10'd747: bits = 16'h0300; // [ row 11
            10'd748: bits = 16'h0300; // [ row 12
            10'd749: bits = 16'h0300; // [ row 13
            10'd750: bits = 16'h03e0; // [ row 14
            10'd751: bits = 16'h03e0; // [ row 15
            // ] : idx 47, ']' ch 93, addr 752-767
            10'd754: bits = 16'h07c0; // ] row 2
            10'd755: bits = 16'h07c0; // ] row 3
            10'd756: bits = 16'h00c0; // ] row 4
            10'd757: bits = 16'h00c0; // ] row 5
            10'd758: bits = 16'h00c0; // ] row 6
            10'd759: bits = 16'h00c0; // ] row 7
            10'd760: bits = 16'h00c0; // ] row 8
            10'd761: bits = 16'h00c0; // ] row 9
            10'd762: bits = 16'h00c0; // ] row 10
            10'd763: bits = 16'h00c0; // ] row 11
            10'd764: bits = 16'h00c0; // ] row 12
            10'd765: bits = 16'h00c0; // ] row 13
            10'd766: bits = 16'h07c0; // ] row 14
            10'd767: bits = 16'h07c0; // ] row 15
            // . : idx 48, '.' ch 46, addr 768-783
            10'd782: bits = 16'h0180; // . row 14
            10'd783: bits = 16'h0180; // . row 15
            // sqrt : idx 49, ch 26, addr 784-799
            10'd784: bits = 16'h007f; // sqrt row 0
            10'd785: bits = 16'h007f; // sqrt row 1
            10'd786: bits = 16'h0060; // sqrt row 2
            10'd787: bits = 16'h0060; // sqrt row 3
            10'd788: bits = 16'h0060; // sqrt row 4
            10'd789: bits = 16'h00c0; // sqrt row 5
            10'd790: bits = 16'h00c0; // sqrt row 6
            10'd791: bits = 16'h00c0; // sqrt row 7
            10'd792: bits = 16'h0180; // sqrt row 8
            10'd793: bits = 16'h0180; // sqrt row 9
            10'd794: bits = 16'h6180; // sqrt row 10
            10'd795: bits = 16'h3300; // sqrt row 11
            10'd796: bits = 16'h1b00; // sqrt row 12
            10'd797: bits = 16'h0f00; // sqrt row 13
            10'd798: bits = 16'h0600; // sqrt row 14
            10'd799: bits = 16'h0600; // sqrt row 15
            // pi : idx 50, ch 27, addr 800-815
            10'd805: bits = 16'h1ff8; // pi row 5
            10'd806: bits = 16'h1ff8; // pi row 6
            10'd807: bits = 16'h0630; // pi row 7
            10'd808: bits = 16'h0630; // pi row 8
            10'd809: bits = 16'h0630; // pi row 9
            10'd810: bits = 16'h0630; // pi row 10
            10'd811: bits = 16'h0630; // pi row 11
            10'd812: bits = 16'h0630; // pi row 12
            10'd813: bits = 16'h0630; // pi row 13
            10'd814: bits = 16'h0630; // pi row 14
            10'd815: bits = 16'h0c18; // pi row 15
            // inf : idx 51, ch 28, addr 816-831
            10'd822: bits = 16'h1818; // inf row 6
            10'd823: bits = 16'h3c3c; // inf row 7
            10'd824: bits = 16'h6666; // inf row 8
            10'd825: bits = 16'h63c6; // inf row 9
            10'd826: bits = 16'h63c6; // inf row 10
            10'd827: bits = 16'h6666; // inf row 11
            10'd828: bits = 16'h3c3c; // inf row 12
            10'd829: bits = 16'h1818; // inf row 13
            default: bits = 16'h0000;
        endcase
    end
endmodule
