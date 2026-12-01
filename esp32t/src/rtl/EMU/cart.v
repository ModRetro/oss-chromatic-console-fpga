// cart.v
//`include "header.vh"

module cart
(
    input               hclk,
    input               pclk,
    input               ce,
    input               ce_2x,
    input               gbreset,
    input               cpu_speed,
    input               cpu_halt,
    input               cpu_stop,
    input               DMA_on,
    input               hdma_active,
    input               hdma_cart_active,
    input               hdma_cart_rd,
    input               hdma_cart_phi,
    input               wr,
    input               rd,
    input   [15:0]      a,
    input   [7:0]       CART_DOUT,
    input               nCS,
    input   [2:0]       TSTATEo,

    output  reg [15:0]  CART_A,
    output              CART_CLK,
    output              CART_CS,
    input   [7:0]       CART_D_IN,
    output  [7:0]       CART_D_OUT,
    output              CART_RD,
    output              CART_WR,
    output              CART_DATA_DIR_E,
    output  reg [7:0]   CART_DIN_r1
);

    reg CART_DATA_DIR = 1'd0;
  
    reg CART_CS_cpu = 1'b1;
    reg CART_RD_cpu;
    reg CART_WR_cpu = 1'b1;

    // HDMA can change the cartridge address every 2 MHz cycle even
    // in normal CPU speed. Use the same phase as the HDMA engine.
    assign CART_CS = hdma_cart_active ? nCS : CART_CS_cpu;
    assign CART_RD = hdma_cart_active ? ~hdma_cart_rd : CART_RD_cpu;
    assign CART_WR = hdma_cart_active ? 1'b1 : CART_WR_cpu;
    assign CART_DATA_DIR_E = hdma_cart_active ? 1'b1 : ~CART_DATA_DIR;

    reg phi;
    assign CART_CLK = hdma_cart_active ? hdma_cart_phi : phi;
    
    reg [7:0]   CART_DOUT_r1;
    assign CART_D_OUT = CART_DOUT_r1;

    wire [7:0]  CART_DIN; 
    assign CART_DIN = CART_D_IN;
    always@(negedge pclk)
    begin
        if (rd | DMA_on) CART_DIN_r1 <= CART_DIN;
    end

    reg [3:0] counter;
    wire auplow = (counter == 3)&~cpu_speed;
    wire auphigh = (counter == 1)&cpu_speed;
    wire aup = auplow | auphigh;
    always@(posedge pclk)
        if(aup|cpu_stop|~cpu_halt|DMA_on)
            CART_A <= a;
    
    reg DMA_on_r1;
    always@(posedge hclk)
        DMA_on_r1 <= DMA_on;
    
    reg p1;
    reg p2;
    reg [1:0] phiCnt;
    always@(posedge hclk)
    begin
        if(gbreset)
        begin
            CART_DATA_DIR <= 1'b0;
            CART_RD_cpu <= 1'd1;
            CART_WR_cpu <= 1'd1;
            CART_CS_cpu <= 1'd1;
            counter <= 'd9;
            phi     <= 'd0;
        end
        else
        begin
            p1 <= ce_2x&~ce;
            p2 <= ce_2x&ce;
            CART_DOUT_r1 <= CART_DOUT;
            // a is valid on first cycle of TSTATE=0, until end of TSTATE=4
            // nCS is valid on first cycle of TSTATE=0, until end of TSTATE=4
            // wr is valid on first cycle of TSTATE=0, until end of TSTATE=4
            // dout is valid on first cycle of TSTATE=2, until ?
                
            // With ~16Mhz we have 16 cycles per low speed cycle
            if(~cpu_speed)
            begin
                if(~cpu_halt | (TSTATEo == 3'd4)&p2)
                    counter <= 'd0;
                else
                    counter <= counter + 1'd1;

                case(counter)
                16'd0:
                begin
                    if(cpu_halt)
                        phi     <=   1'd1;
                    CART_RD_cpu <=   1'd0;
                    CART_CS_cpu <=   1'd1;
                end
                16'd3:
                begin
//                    CART_A <= a;
                    if(wr)
                        CART_RD_cpu        <= 1'd1;
                end
                16'd4:
                begin
                    CART_CS_cpu <= nCS;
                end
                16'd7:
                    if(wr)
                        CART_DATA_DIR   <= 1'd1;
                16'd8:
                begin
                    phi             <= 1'd0;
                    if(wr)
                    begin
                        CART_WR_cpu         <= 1'd0;
                    end
                end
                16'd14:
                begin
                    CART_WR_cpu         <= 1'd1;
                    CART_DATA_DIR   <=  1'd0;
                end
                endcase
            end
            else
            begin // 8MHz mode
                if(~cpu_halt | cpu_stop | (TSTATEo == 3'd4)&~ce_2x)
                    counter <= 'd0;
                else
                    counter <= counter + 1'd1;
                                       
                    phiCnt <= phiCnt + 1'd1;
                
                case(counter)
                16'd0:
                begin
                    if(cpu_halt & ~cpu_stop) begin
                        if (~hdma_active) begin
                           phi     <= 1'd1;
                           phiCnt  <= 2'd0;  
                        end else begin
                           if (phiCnt == 2'd3) begin
                              phi <= ~phi;
                           end
                        end
                    end
                    CART_RD_cpu <=   1'd0;
                    CART_CS_cpu <=   1'd1;
                end
                16'd1:
                begin
                    CART_CS_cpu <= nCS;
                    if(wr)
                        CART_RD_cpu        <= 1'd1;
                end
                16'd3:
                    if(wr)
                        CART_DATA_DIR   <= 1'd1;
                16'd4:
                begin
                    phi             <= 1'd0;
                    if(wr)
                    begin
                        CART_WR_cpu         <= 1'd0;
                    end
                end
                16'd7:
                begin
                    CART_WR_cpu         <= 1'd1;
                    CART_DATA_DIR   <=  1'd0;
                end
                endcase
            end
        end
    end
    
endmodule
