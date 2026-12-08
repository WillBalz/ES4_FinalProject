//Runs logic for flappy bird
//In: Clk, jumpIn
//Out: Pipe (x,y), bird Y, speed?
//640x480


//TO DO: USE LFSR FOR PIPE GENERATION
module gameLogic #(
	parameter int GAME_WIDTH  = 320,
    parameter int GAME_HEIGHT = 360,
    parameter int GAP         = 70,
    parameter int BIRDX       = 20,
    parameter int BIRDWIDTH   = 24,
    parameter int BIRDHEIGHT  = 20,
    parameter int PIPEWIDTH   = 30,
	parameter int PIPE_SPEED  =  1,
	parameter int FLAP_SPEED  =  4
	) (
	input logic jumpIn,
	input logic match_reset,
	input logic clk,
	input logic frameTick, //feel free to ask adam what this is. It will come from some vga module and effective be 1 on frame ticks
	output logic signed [10:0] pipeX,
	output logic [9:0] pipeY,
	output logic [9:0] birdHeight,
	output logic [13:0] score = 0,
	output logic [15:0] score_bcd = 0
);
	
	localparam int GAP_CENTER = (GAME_HEIGHT - GAP) / 2;

	logic boot = 1;
	logic pipe_counted = 0;
	logic [5:0] lfsr = 6'b011010;
	//velocity of bird will be added to its position, FIRST BIT IS SIGN BIT
	logic signed [4:0] velocity = 0;

	wire signed [11:0] next_y =
		$signed({2'b00, birdHeight}) - velocity; // signed two's complement
	integer next_gap;

	wire collision = 
		(BIRDX < pipeX + PIPEWIDTH) &&
		(BIRDX + BIRDWIDTH > pipeX) &&
		(
			birdHeight < pipeY ||
			birdHeight + BIRDHEIGHT > pipeY + GAP
		);

	always_comb begin
		next_gap = GAP_CENTER + 
			(lfsr[0] ? int'(lfsr[5:1]) : -int'(lfsr[5:1]));
		//filter through to make all pipes valid
		if (next_gap < 0)
			next_gap = 0;

		if (next_gap > GAME_HEIGHT - GAP)
			next_gap = GAME_HEIGHT - GAP;
	end

	always_ff @(posedge clk) begin
		if (boot || match_reset) begin
			boot <= 0;

			pipeX <= 11'(GAME_WIDTH);
			pipeY <= 10'(GAP_CENTER);
			birdHeight <= 10'((GAME_HEIGHT - BIRDHEIGHT) / 2);

			velocity <= 0;
			pipe_counted <= 0;
			lfsr <= 6'b011010;

			score <= 0;
			score_bcd <= 0;
		end else if (frameTick) begin
			if (collision) begin
				// respawn without clearing score
				pipeX <= 11'(GAME_WIDTH);
				pipeY <= 10'(GAP_CENTER);
				birdHeight <= 10'((GAME_HEIGHT - BIRDHEIGHT) / 2);

				velocity <= 0;
				pipe_counted <= 0;
			end else begin
				//recycle only after whole pipe leaves screen
				if (pipeX <= -PIPEWIDTH) begin
					pipeX <= 11'(GAME_WIDTH);
					pipeY <= 10'(next_gap);
					pipe_counted <= 0;

					lfsr <= {lfsr[4:0], lfsr[5] ^ lfsr[4]};
				end else begin
					pipeX <= pipeX - 11'(PIPE_SPEED);
				end

				//award once when bird gets past pipe's right edge
				if (!pipe_counted && pipeX + PIPEWIDTH <= BIRDX) begin
					pipe_counted <= 1;

					//stop at 9999 
					if (score < 14'd9999) begin
						score <= score + 14'd1;

						// increment decimal display digits
						if (score_bcd[3:0] != 9) begin
							score_bcd[3:0] <= score_bcd[3:0] + 4'd1;
						end else begin
							score_bcd[3:0] <= 0;

							if (score_bcd[7:4] != 9) begin
								score_bcd[7:4] <= score_bcd[7:4] + 4'd1;
							end else begin
								score_bcd[7:4] <= 0;
								
								if (score_bcd[11:8] != 9) begin
									score_bcd[11:8] <=  
										score_bcd[11:8] + 4'd1;
								end else begin
									score_bcd[11:8] <= 0;
									score_bcd[15:12] <= score_bcd[15:12] + 4'd1;
								end
							end
						end
					end
				end

				//hold the A button applies upward velo
				if (jumpIn) velocity <= 5'(FLAP_SPEED);
				else if (velocity > -5'sd6) velocity <= velocity - 5'sd1;

				if (next_y < 0) birdHeight <= 0;
				else if (next_y > GAME_HEIGHT - BIRDHEIGHT) birdHeight <= 10'(GAME_HEIGHT - BIRDHEIGHT);
				else birdHeight <= next_y[9:0];
			end
		end
	end
endmodule