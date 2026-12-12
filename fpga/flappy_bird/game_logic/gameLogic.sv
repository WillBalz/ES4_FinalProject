//Runs logic for flappy bird
//In: Clk, jumpIn
//Out: Pipe (x,y), bird Y, speed?
//640x480


//TO DO: USE LFSR FOR PIPE GENERATION
module gameLogic #(
	//again these are default dimensions that can be overridden
	parameter int GAME_WIDTH  = 320,
    parameter int GAME_HEIGHT = 360,
	// GAP is the distance between the bottom and top pipe, like the clearance for the bird
    parameter int GAP         = 125,

	//bird's fixed horizontal position, left edge
    parameter int BIRDX       = 20,

	//collision box
    parameter int BIRDWIDTH   = 24,
    parameter int BIRDHEIGHT  = 20,


    parameter int PIPEWIDTH   = 30,

	//upward velocity applied while the jump button is held
	// the units are pixels per frame
	parameter int FLAP_SPEED  =  4
	) (
	//jumpIn is the held-button state, and top synchronizes it
	input logic jumpIn,

	//match reset from top
	//this clears the score, unlike when a collision occurs
	input logic match_reset,

	// currently, this is just the vga pixel clk
	input logic clk,

	// one-clock high happening once per visible video frame
	// not using this as a separate clock to run registers though
	input logic frameTick, 

	input logic round_reset,
	input logic playing,

	// left edge of pipe, 
	// signed so it can be negative and slide off the left edge
	output logic signed [10:0] pipeX,

	// this is the top edge of the pipe opening
	output logic [9:0] pipeY,

	// this is the top edge of the bird. this is a position, 
	// and doesn't have to do with the bird's size
	output logic [9:0] birdHeight,

	// binary score for comparing players later
	// we cap at 9999
	output logic [13:0] score = 0,

	// same score but saved as 4 decimal digits for score_sprite
	output logic [15:0] score_bcd = 0,
	output logic [19:0] speed_bcd = 20'h00200
);
	// the opening's top edge when the opening is centered
	// like if GAME_HEIGHT is 240 and GAP is 100,
	// the opening between the pipes goes from (240-100)/2 
	// (70) to 169
	localparam int GAP_CENTER = (GAME_HEIGHT - GAP) / 2;

	localparam logic signed [10:0] PASS_PIPE_X = 11'(BIRDX - PIPEWIDTH);

	// speed and internal position use units of 1/16 pixel
	localparam logic [13:0] SPEED_START = 7'd32; // 2 pixels/frame
	localparam logic [13:0] SPEED_STEP  = 7'd16;  // 0.25 pixels/frame

	logic [13:0] pipe_speed;
	logic [1:0] passes_since_speedup;

	// same integer range as pipeX, plus four fractional bits
	logic signed [14:0] pipe_x_fixed;

	// renderer and collision logic still see whole pixels
	assign pipeX = pipe_x_fixed[14:4];

	// initialized to high, causes first clock edge to initialize the game
	logic boot = 1;

	// has the current pipe awarded its point?
	// without this, the pipe gives a point on every frame of passing it
	logic pipe_counted = 0;

	// linear feedback shift register for deterministic 
	// pseudo random numbers
	// nonzero starting state is important since this uses XOR
	logic [5:0] lfsr = 6'b011010;

	// signed 5-bit velocity 
	// we're using positive -> upward, negative -> downward
	// which is why the position calculation subtracts velocity 
	logic signed [4:0] velocity = 0;

	//continuously calculate next candidate vertical position
	// {2'b00, birdHeight} zero-extends the unsigned position to 12 bits
	// $signed() interprets the extended value as signed
	// the extra width is necessary because some intermediate values might be 
	// out of range, and we can detect them before storing a new 10 bit positon
	// this is a wire, so it is assigned continuously
	wire signed [11:0] next_y =
		$signed({2'b00, birdHeight}) - velocity; // signed two's complement
	
	// candidate position for the NEXT PIPE opening
	integer next_gap;

	// a collision is when there's horizontal overlap with bird and pipe rectangles
	// AND the bird extends outside the pipe's vertical opening
	wire collision_now = 
		(BIRDX < pipeX + PIPEWIDTH) &&
		(BIRDX + BIRDWIDTH > pipeX) &&
		(
			birdHeight < pipeY ||
			birdHeight + BIRDHEIGHT > pipeY + GAP
		);

	logic collision = 1'b0;
	
	logic pipe_passed = 1'b0;

	// we are pipelining! splitting this calculation across registers
	// this was previously not working because we were trying to do 
	// to much stuff in one clock cycle
	always_ff @(posedge clk) begin
		if (boot || match_reset || round_reset) begin
			collision <= 1'b0;
			pipe_passed <= 1'b0;
		end else begin 
			collision <= collision_now;
			pipe_passed <= (pipeX <= PASS_PIPE_X);
		end
	end

	always_comb begin
		// using the low LFSR bit to choose above/below the center 1/0
		// and the other 5 bits as an offset *magnitude* 
		next_gap = GAP_CENTER + 
			(lfsr[0] ? int'(lfsr[5:1]) : -int'(lfsr[5:1]));

		// make sure the top of the pipe opening is on the screen
		if (next_gap < 0)
			next_gap = 0;
		// also make sure the bottom of the opening is on the screen
		if (next_gap > GAME_HEIGHT - GAP)
			next_gap = GAME_HEIGHT - GAP;
	end

	always_ff @(posedge clk) begin

		//highest priority computation is whether the game is initialized / reset
		if (boot || match_reset || round_reset) begin
			boot <= 0;
			pipe_speed <= SPEED_START;
			speed_bcd <= 20'h00200;
			passes_since_speedup <= 0;

			// the pipe begins a little bit beyond the right edge of the window 
			pipe_x_fixed <= 15'(GAME_WIDTH * 16);

			// start with a centered pipe opening
			pipeY <= 10'(GAP_CENTER);

			// center the bird's collision box vertically
			birdHeight <= 10'((GAME_HEIGHT - BIRDHEIGHT) / 2);

			velocity <= 0;
			pipe_counted <= 0;

			// restart pseudo-random sequence in new match
			lfsr <= 6'b011010;

			// a new match clears both scoreboards
			score <= 0;
			score_bcd <= 0;

		end else if (frameTick && playing) begin
			if (collision) begin
				// respawn without clearing score
				// this death restarts the player's bird and pipe
				pipe_speed <= SPEED_START;
				speed_bcd <= 20'h00200;
				passes_since_speedup <= 0;
				pipe_x_fixed <= 15'(GAME_WIDTH * 16);
				pipeY <= 10'(GAP_CENTER);
				birdHeight <= 10'((GAME_HEIGHT - BIRDHEIGHT) / 2);

				velocity <= 0;
				pipe_counted <= 0;

				// score and score_bcd retain their values through a death
				// hence they are not reassigned on collision

		
			end else begin
				// the pipe is fully off the screen when its right edge is <= 0
				// pipeX + PIPEWIDTH <= 0 is the conditional inequality here
				if (pipeX <= -PIPEWIDTH) begin
					pipe_x_fixed <= 15'(GAME_WIDTH * 16);

					// choose new opening with current lfsr state
					pipeY <= 10'(next_gap);

					// this is a new pipe, so it hasn't given a score yet
					pipe_counted <= 0;

					//shift the shift register and insert new feedback bit
					// btw {... , ...} means concatenate
					// pipeY above uses pre-update state
					lfsr <= {lfsr[4:0], lfsr[5] ^ lfsr[4]};

				end else begin
					// move pipe left by PIPE_SPEED pixels 
					pipe_x_fixed <= pipe_x_fixed - $signed({1'b0, pipe_speed});
				end

				//award once when bird gets past pipe's right edge
				// checking pipe_counted to make sure we only award once per pipe
				// the pipeX update above hasn't taken effect yet
				if (!pipe_counted && pipe_passed) begin

					pipe_counted <= 1;

					//stop at 9999 
					// additional increments don't wrap score to 0
					if (score < 14'd9999) begin
						if (passes_since_speedup == 2'd2) begin
							passes_since_speedup <= 0;
							pipe_speed <= pipe_speed + SPEED_STEP;
							// long addition to account for all the bits of spped_bcd
							case (speed_bcd[7:0])
								8'h00: speed_bcd[7:0] <= 8'h25;
								8'h25: speed_bcd[7:0] <= 8'h50;
								8'h50: speed_bcd[7:0] <= 8'h75;

								8'h75: begin
									speed_bcd[7:0] <= 8'h00;

									if (speed_bcd[11:8] != 4'd9) begin
										speed_bcd[11:8] <= speed_bcd[11:8] + 4'd1;
									end else begin
										speed_bcd[11:8] <= 0;

										if (speed_bcd[15:12] != 4'd9) begin
											speed_bcd[15:12] <= speed_bcd[15:12] + 4'd1;
										end else begin
											speed_bcd[15:12] <= 0;
											speed_bcd[19:16] <= speed_bcd[19:16] + 4'd1;
										end
									end
								end
								default: speed_bcd[7:0] <= 8'h00;
							endcase
						end else begin
							passes_since_speedup <= passes_since_speedup + 2'd1;
						end
						score <= score + 14'd1;

						// now we deal with the BCD version
						// literally doing addition like elementary school kids
						// carrying the 1 if the sum is > 9

						// this is the ones digit
						if (score_bcd[3:0] != 9) begin
							score_bcd[3:0] <= score_bcd[3:0] + 4'd1;
						end else begin
							// the ones digit was 9, so set it to 0 and carry to tens
							score_bcd[3:0] <= 0;
							
							// tens digit
							if (score_bcd[7:4] != 9) begin
								score_bcd[7:4] <= score_bcd[7:4] + 4'd1;
							end else begin
								// clear only tens digit
								score_bcd[7:4] <= 0;
								
								// hundreds digit
								// not that anyone would ever get here but ...
								if (score_bcd[11:8] != 9) begin
									score_bcd[11:8] <=  
										score_bcd[11:8] + 4'd1;
								end else begin
									score_bcd[11:8] <= 0;

									// thousands digit
									// 9999 cap, no overflow
									score_bcd[15:12] <= score_bcd[15:12] + 4'd1;
								end
							end
						end
					end
				end

				// set velocity for next movement
				// this is happening after all that stuff since this is all non blocking

				//hold the A button applies FLAP_SPEED every frame
				if (jumpIn) velocity <= 5'(FLAP_SPEED);

				// otherwise gravity reduces upward velo
				// terminal velocity is -6
				else if (velocity > -5'sd6) velocity <= velocity - 5'sd1;

				// store next position, kept inside game area
				// next_y uses the OLD velocity
				// the velocity assignment above takes effect after this edge
				// so a newly detected jump changes the velocity now, and that velocity moves the bird in the next frame
				if (next_y < 0) birdHeight <= 0;
				else if (next_y > GAME_HEIGHT - BIRDHEIGHT) birdHeight <= 10'(GAME_HEIGHT - BIRDHEIGHT);
				else birdHeight <= next_y[9:0];

				// reaching the ceiling or floor doesn't let bird go higher/lower
				// doesn't count as a death
			end
		end
	end
endmodule