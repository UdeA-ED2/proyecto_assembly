/*
 * This module is the TOP of the RISC-V single-cycle processor + Peripherals
 */ 
module top(input  logic       clk, nreset,
           input  logic [9:0] switches,
           output logic [9:0] leds,
           // Puertos físicos nuevos: Teclado 4x4 y Pantalla LCD
           input  logic [3:0] keypad_rows,
           output logic [3:0] keypad_cols,
           output logic       lcd_rs, lcd_rw, lcd_e,
           output logic [7:0] lcd_db);
    
    logic MemWrite, nSyncReset, syncReset;
    logic [31:0] PCNext, Instr, ReadData;
    logic [31:0] WriteData, DataAdr;

    // Cables internos hacia controladores de teclado y LCD
    logic [8:0] keypad_data;
    logic       keypad_ack;
    logic [8:0] lcd_data;
    logic       lcd_start;
    logic       lcd_busy;
	 
    // Divisor de reloj: 50 MHz -> 3.125 MHz
    logic clk_1hz;

    clk_divider #(
        .F_CLK(50_000_000),
        .F_OUT(3125000)
    ) div_1hz (
        .clk     (clk),
        .reset   (~nreset),
        .clk_out (clk_1hz)
    );

    assign syncReset = ~nSyncReset;

    // Instancia de Memoria + Decodificador MMIO
    mem mem(
        .clk         (clk_1hz),
        .reset       (syncReset),
        .we2         (MemWrite),
        .a1          (PCNext),
        .a2          (DataAdr),
        .wd          (WriteData),
        .rd1         (Instr),
        .rd2         (ReadData),
        .switches    (switches),
        .leds        (leds),
        .keypad_data (keypad_data),
        .keypad_ack  (keypad_ack),
        .lcd_data    (lcd_data),
        .lcd_start   (lcd_start),
        .lcd_busy    (lcd_busy)
    );
    
    // Instancia del Procesador RISC-V + FPU
    riscvsingle rvsingle(
        .clk       (clk_1hz),
        .reset     (syncReset),
        .PCNext    (PCNext),
        .Instr     (Instr),
        .MemWrite  (MemWrite),
        .ALUResult (DataAdr),
        .WriteData (WriteData),
        .ReadData  (ReadData)
    );

    // Instancia del Controlador de Teclado 4x4 con Debouncing
    keypad_ctrl u_keypad (
        .clk      (clk_1hz),
        .reset    (syncReset),
        .rows     (keypad_rows),
        .cols     (keypad_cols),
        .ack      (keypad_ack),
        .key_data (keypad_data)
    );

    // Instancia del Controlador de Pantalla LCD 16x2
    lcd_ctrl u_lcd (
        .clk     (clk_1hz),
        .reset   (syncReset),
        .start   (lcd_start),
        .data_in (lcd_data),
        .busy    (lcd_busy),
        .lcd_rs  (lcd_rs),
        .lcd_rw  (lcd_rw),
        .lcd_e   (lcd_e),
        .lcd_db  (lcd_db)
    );
    
    // Reset síncrono
    flopr #(1) resetReg(clk_1hz, ~nreset, 1'b1, nSyncReset);

endmodule