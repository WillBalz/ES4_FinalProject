# generate_font_rom.py

#    originally we had a giant case statement that took the character
#    index and row number and returned the corresponding 16 bits
#   of the character's bitmap

#   we can also look at these bitmaps column by column and figure
#  out which rows need to have each particular pixel turned on

#   since each LUT takes 4 inputs, there are 16 possible input
#  combinations, so we can encode the entire truth table into
# a 16 bit hex value

#   the 4 inputs concatenated {I3, I2, I1, I0} give us the index
#  of the bit in LUT_INIT that gets sent to the output
#
#   for example, in the original bitmap for the infinity symbol,
#  bit 14 was only high for rows 8 thru 11 inclusive

#  so we can use 16'h0f00 = 16'b0000_1111_0000_0000
# as our LUT_INIT and pass in the 4 bits of row as inputs

#   then we just AND that output with another signal that checks
#  whether we're actually rendering the infinity symbol

#   do this for every character and OR together the appropriate
#  outputs for each of the 16 bits, reusing identical LUTs
# wherever possible to save logic cells

import re
import subprocess

# each character has 16 rows of 16 pixels
# there are 52 different characters in the original font
bitmap = [[0] * 16 for i in range(52)]

# the old case statement looks like this
# 10'd2: bits = 16'h07e0;
# so grab the address and the corresponding 16 bits
pattern = r"10'd(\d+):\s*bits\s*=\s*16'h([0-9a-fA-F]{4})"

for addr, value in re.findall(pattern, old_font):
    addr = int(addr)

    # remember the address was 16 * idx + row
    idx = addr // 16
    row = addr % 16

    bitmap[idx][row] = int(value, 16)


# these are all the ascii values in the same order
# as the original font_rom case statement

codes = []

# numbers 0 thru 9
for i in range(48, 58):
    codes.append((i,))

# uppercase and lowercase letters have the same bitmap
# their ascii values are conveniently 32 apart
for i in range(65, 91):
    codes.append((i, i + 32))

# math symbols and punctuation
# 127 is the integral
# 26, 27, 28 are sqrt, pi, infinity respectively
for i in [40, 41, 42, 43, 127, 45, 47, 61, 94,
          124, 91, 93, 46, 26, 27, 28]:
    codes.append((i,))


# keep track of the luts we've already made
# since there's no reason to allocate another logic cell
# to do the same thing
luts = {}

# these are just strings that we're going to
# put into the systemverilog file
ch = [f"ch[{i}]" for i in range(7)]
row = [f"row[{i}]" for i in range(4)]


# make a lut given its truth table and its inputs
def make_lut(mask, inputs):

    inputs = list(inputs)

    # SB_LUT4 always takes 4 inputs
    # so just tie the unused ones to ground
    while len(inputs) < 4:
        inputs.append("1'b0")

    # need to check both the truth table AND the inputs
    # before we can say two luts are the same
    key = (mask, tuple(inputs))

    if key in luts:
        return luts[key]

    # name each new wire n0, n1, n2, etc
    name = f"n{len(luts)}"
    luts[key] = name

    print(f"    wire {name};")

    # 04x converts the truth table into 4 hex digits
    # so like 15 becomes 000f
    print(
        f"    SB_LUT4 #(.LUT_INIT(16'h{mask:04x})) lut_{name} "
        f"(.I0({inputs[0]}), .I1({inputs[1]}), "
        f".I2({inputs[2]}), .I3({inputs[3]}), .O({name}));"
    )

    return name


# make a wire that turns on when we have a specific character
def character_match(char_codes):

    # ascii is 7 bits and we only have 4 inputs per lut
    # so we'll use one lut to check the bottom 4 bits
    # and another to check the top 3 bits

    # & 15 keeps just the bottom 4 bits
    low = char_codes[0] & 15

    # put a 1 in the truth table at the index we want
    low_match = make_lut(1 << low, ch[:4])

    # the second lut gets the upper 3 bits and the output
    # of the first lut as its fourth input
    mask = 0

    for code in char_codes:

        high = code >> 4

        # low_match is I3 so it contributes 8 to the index
        # we only want the output high if low_match is high
        # AND the upper 3 bits match
        mask |= 1 << (8 + high)

    # for letters this lets us check for both upper and
    # lowercase in the same lut
    return make_lut(mask, ch[4:] + [low_match])


# this is for combining multiple conditions into one lut
# for example [(a,b), (c,d)] means (a && b) || (c && d)
#
# this is useful because we can check if we're on the right
# character AND the right row for two characters at once
def combine(terms):

    # if there's only one wire we can just use it directly
    if len(terms) == 1 and len(terms[0]) == 1:
        return terms[0][0]

    # get all the different input wires
    # using a set so we don't use the same wire twice
    inputs = sorted({wire for term in terms for wire in term})

    mask = 0

    # 4 inputs means 16 possible combinations
    # so lets just go through all of them and figure out
    # which ones should give us a 1
    for i in range(16):

        # figure out which input wires are high
        # for this particular combination
        high = set()

        for j, wire in enumerate(inputs):
            if i & (1 << j):
                high.add(wire)

        # all() is essentially AND
        # any() is essentially OR
        if any(all(wire in high for wire in term) for term in terms):
            mask |= 1 << i

    return make_lut(mask, inputs)


# actually start writing the systemverilog

print("module font_rom(input wire [6:0] ch, input wire [3:0] row, output wire [15:0] bits);")

# make the character selection wires first
# these can be reused for every column of every bitmap
selected = []

for char_codes in codes:
    selected.append(character_match(char_codes))


# now we need to figure out each of the 16 output bits
# individually
for bit in range(16):

    terms = []

    for idx in range(len(bitmap)):

        # mask tells us which of the 16 rows have this
        # particular pixel lit up for this character
        mask = 0

        for y in range(16):

            if bitmap[idx][y] & (1 << bit):
                mask |= 1 << y

        # if every row has this pixel lit up we don't
        # even need to check the row
        if mask == 0xffff:
            terms.append((selected[idx],))

        # otherwise make a lut that checks the row
        # and pair it with the character selection wire
        elif mask != 0:
            row_match = make_lut(mask, row)

            terms.append((selected[idx], row_match))

        # if mask is 0 this character never needs this
        # pixel so we can ignore it entirely


    # each term has at most 2 inputs
    # one for the character and one for the row
    # so we can fit 2 terms into each 4 input lut
    nodes = []

    for i in range(0, len(terms), 2):
        nodes.append(combine(terms[i:i+2]))


    # now we just need to OR all the resulting wires together
    # again we can only do 4 inputs at a time
    # so keep doing this until we have one wire left
    while len(nodes) > 1:

        next_nodes = []

        for i in range(0, len(nodes), 4):

            group = [(n,) for n in nodes[i:i+4]]

            next_nodes.append(combine(group))

        nodes = next_nodes


    # the last remaining wire tells us whether this
    # particular pixel should be on or off
    if nodes:
        print(f"    assign bits[{bit}] = {nodes[0]};")

    # if no character ever uses this column just ground it
    else:
        print(f"    assign bits[{bit}] = 1'b0;")


print("endmodule")