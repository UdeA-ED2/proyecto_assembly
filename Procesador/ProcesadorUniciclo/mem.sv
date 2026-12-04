module mem #(parameter WIDTH=32, DEPTH=1<<12)( // Ampliado a 4096 palabras (16 KB)
            input  logic clk, reset, we2, 
            input  logic [WIDTH-1:0] a1, a2, wd, 
            output logic [WIDTH-1:0] rd1, rd2, 
            input  logic [9:0] switches, 
            output logic [9:0] leds,
            // Puertos nuevos para Teclado 4x4 y Pantalla LCD
            input  logic [8:0] keypad_data,
            output logic       keypad_ack,
            output logic [8:0] lcd_data,
            output logic       lcd_start,
            input  logic       lcd_busy);
    
    localparam addr_bits = $clog2(DEPTH); 
    
    logic [WIDTH-1:0] rd_A, rd_B;
    logic [addr_bits-1:0] addr_A, addr_B;
    logic we_B, led_in, switches_in;
    logic keypad_in, keypad_ack_in, lcd_data_in, lcd_status_in;
    logic memoryMappedDevice;
    
    altsyncram #(
        .OPERATION_MODE("BIDIR_DUAL_PORT"),
        .INIT_FILE("mem.mif"),
        .WIDTH_A(WIDTH),
        .WIDTHAD_A(addr_bits),
        .WIDTH_B(WIDTH),
        .WIDTHAD_B(addr_bits)
    ) 
    u_mem(
        .clock0(clk),
        .address_a(addr_A),
        .q_a(rd_A),
    
        .clock1(~clk),
        .address_b(addr_B),
        .wren_b(we_B),
        .data_b(wd),
        .q_b(rd_B)
    );
    
    always_comb begin
        if (reset) begin
            addr_A = '0;
            we_B   = 1'b0;
        end else begin
            addr_A = a1[addr_bits+1:2];
            we_B   = (memoryMappedDevice) ? '0 : we2;
        end
    end
    
    assign rd1    = rd_A;
    assign addr_B = a2[addr_bits+1:2];

    // Decodificación de direcciones MMIO
    assign led_in        = (a2 == 32'hFF20_0000);
    assign switches_in   = (a2 == 32'hFF20_0040);
    assign keypad_in     = (a2 == 32'hFF20_0080);
    assign keypad_ack_in = (a2 == 32'hFF20_0084);
    assign lcd_data_in   = (a2 == 32'hFF20_00C0);
    assign lcd_status_in = (a2 == 32'hFF20_00C4);

    assign memoryMappedDevice = led_in || switches_in || keypad_in ||
                                keypad_ack_in || lcd_data_in || lcd_status_in;
    
    // Lectura desde memoria RAM o periféricos mapeados (lw)
    always_comb begin
        if (switches_in)
            rd2 = {22'b0, switches};
        else if (keypad_in)
            rd2 = {23'b0, keypad_data}; // Bit [8] = key_valid, Bits [7:0] = ASCII
        else if (lcd_status_in)
            rd2 = {31'b0, lcd_busy};  // Entrega bit[0] = busy en 0xFF2000C4
        else
            rd2 = rd_B;
    end
            
    // Escritura en LEDs (sw a 0xFF20_0000)
    always_ff @(posedge clk) begin
        if (reset)
            leds <= 10'b0;
        else if (led_in && we2)
            leds <= wd[9:0];
    end

    // Pulsos inmediatos de control hacia Teclado y LCD durante el ciclo de sw
    assign keypad_ack = (!reset) && we2 && keypad_ack_in;
    assign lcd_start  = (!reset) && we2 && lcd_data_in;
    assign lcd_data   = wd[8:0];
    
endmodule