//Runs logic for flappy bird
//In: Clk, jumpIn
//Out: Pipe (x,y), bird Y, speed?
//640x480


//TO DO: USE LFSR FOR PIPE GENERATION
module gameLogic #(
	parameter GAP = 70,
	parameter BIRDX = 30,
	parameter BIRDWIDTH = 30,
	parameter PIPEWIDTH = 30) (
	
	input logic jumpIn,
	input logic clk,
	input logic frameTick, //feel free to ask adam what this is. It will come from some vga module and effective be 1 on frame ticks
	output logic [9:0] pipeX,
	output logic [9:0] pipeY,
	output logic [9:0] birdHeight );
	
	logic [5:0] lfsr = 5'b11010;
	
	//velocity of bird will be added to its position, FIRST BIT IS SIGN BIT
	logic signed [4:0] velo;
	logic signed [11:0] nextY;
	assign nextY = $signed({2'b00, birdHeight}) - velo;   // moving up = smaller y
	logic reset = 1;
	
	logic collision;
	assign collision = ((birdHeight + GAP < pipeY) | (birdHeight + BIRDWIDTH > pipeY + GAP))
                 & (BIRDX < pipeX + PIPEWIDTH) & (BIRDX + BIRDWIDTH > pipeX);
	
	always_ff @(posedge clk) begin
	
	//Reset code
	if (reset) begin
		pipeX <= 10'd640;
		pipeY <= 10'd170;
		birdHeight <= 10'd170; //Assuming
		velo <= '0;
		reset <= 0;
	
	end
	//Regular clk cycle
	else if (frameTick) begin
	
		if (collision) reset <= 1;
		
	
		pipeX  <= (pipeX == 0) ? 10'd640 : pipeX - 10'd2;		
		if(pipeX == 10'd0) begin //this should be one line, but the lfsr magically lines up with the pipe... so i need to index it here too
			pipeY <= lfsr[0] ? 10'd170 + lfsr: 10'd170 - lfsr;
			
			//Pseudo Random Generation
			lfsr[5:1] <= lfsr[4:0];
			lfsr[0] <= lfsr[5] ^ lfsr[4];
		end
	
		
		//Velocity -1 per clock if jump velo = 15
		if (jumpIn) velo <= 5'sd7;
		else if (velo > -10) velo <= velo - 5'sd1;

		//if (~velo[4]) velo[3:0] <= velo[3:0] - 1'd1;
		//if (velo[4] && (velo[3:0] < 15)) velo[3:0] <= velo[3:0] - 1'd1;
		
		
		if(nextY < 0) birdHeight <= 10'd0;
		else if (nextY > 480 - BIRDWIDTH) birdHeight <= 10'd480 - BIRDWIDTH;
		else birdHeight <= nextY[9:0];
		
		end

	end	
		
		
	
	
endmodule
	
	