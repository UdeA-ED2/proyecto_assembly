module lcd_ctrl #(
    parameter int INIT_WAIT  = 50000, // 50000 * 320 ns = 16.0 ms encendido
    parameter int CLEAR_WAIT = 6250,  // 6250 * 320 ns  = 2.0 ms para Clear/Home
    parameter int CMD_WAIT   = 160,   // 160 * 320 ns   = 51.2 us comando normal
    parameter int E_CYCLES   = 3      // 3 * 320 ns     = 960 ns ancho pulso E
)(
    input  logic       clk,
    input  logic       reset,
    input  logic       start,     // Pulso del CPU al escribir en 0xFF20_00C0
    input  logic [8:0] data_in,   // {RS, DB[7:0]}
    output logic       busy,      // 1 = LCD ocupada, 0 = lista para recibir
    output logic       lcd_rs,    // 0 = Comando, 1 = Dato ASCII
    output logic       lcd_rw,    // Siempre 0 (solo escritura)
    output logic       lcd_e,     // Pulso de habilitación
    output logic [7:0] lcd_db     // Bus de datos de 8 bits hacia LCD
);

    typedef enum logic [3:0] {
        ST_PWR_WAIT,
        ST_INIT_1,
        ST_INIT_2,
        ST_INIT_3,
        ST_INIT_4,
        ST_IDLE,
        ST_E_SETUP,
        ST_E_HIGH,
        ST_E_HOLD,
        ST_WAIT_DONE
    } state_t;

    state_t state, next_after_send;
    logic [19:0] timer;
    logic        rs_reg;
    logic [7:0]  db_reg;

	 assign lcd_rw = 1'b0;   // Siempre en 0 (solo escritura hacia la LCD)
    assign lcd_rs = rs_reg; // Pin RS: 0 = comando, 1 = caracter
    assign lcd_db = db_reg; // Bus paralelo de 8 bits hacia pines D0..D7
    assign busy   = (state != ST_IDLE); // 1 mientras inicializa o transmite

    always_ff @(posedge clk) begin
        if (reset) begin
            state           <= ST_PWR_WAIT;
            next_after_send <= ST_IDLE;
            timer           <= 20'd0;
            rs_reg          <= 1'b0;
            db_reg          <= 8'h00;
            lcd_e           <= 1'b0;
        end else begin
            case (state)
                // 1. Espera inicial de 16 ms tras encender la pantalla
                ST_PWR_WAIT: begin
                    lcd_e <= 1'b0;
                    if (timer >= INIT_WAIT - 1) begin
                        timer <= 20'd0;
                        state <= ST_INIT_1;
                    end else begin
                        timer <= timer + 20'd1;
                    end
                end

                // 2. Comando 0x38: Bus 8 bits, 2 líneas, fuente 5x8
                ST_INIT_1: begin
                    rs_reg          <= 1'b0;
                    db_reg          <= 8'h38;
                    next_after_send <= ST_INIT_2;
                    state           <= ST_E_SETUP;
                end

                // 3. Comando 0x0C: Display encendido, cursor apagado
                ST_INIT_2: begin
                    rs_reg          <= 1'b0;
                    db_reg          <= 8'h0C;
                    next_after_send <= ST_INIT_3;
                    state           <= ST_E_SETUP;
                end

                // 4. Comando 0x01: Limpiar pantalla completa (tarda > 1.52 ms)
                ST_INIT_3: begin
                    rs_reg          <= 1'b0;
                    db_reg          <= 8'h01;
                    next_after_send <= ST_INIT_4;
                    state           <= ST_E_SETUP;
                end

                // 5. Comando 0x06: Incrementar cursor a la derecha automáticamente
                ST_INIT_4: begin
                    rs_reg          <= 1'b0;
                    db_reg          <= 8'h06;
                    next_after_send <= ST_IDLE;
                    state           <= ST_E_SETUP;
                end

                // 6. Estado libre esperando instrucción sw del procesador
                ST_IDLE: begin
                    lcd_e <= 1'b0;
                    timer <= 20'd0;
                    if (start) begin
                        rs_reg          <= data_in[8];
                        db_reg          <= data_in[7:0];
                        next_after_send <= ST_IDLE;
                        state           <= ST_E_SETUP;
                    end
                end

                // 7. Tiempo de establecimiento (Setup) antes de subir E
                ST_E_SETUP: begin
                    lcd_e <= 1'b0;
                    timer <= 20'd0;
                    state <= ST_E_HIGH;
                end

                // 8. Pulso E en alto durante 960 ns
                ST_E_HIGH: begin
                    lcd_e <= 1'b1;
                    if (timer >= E_CYCLES - 1) begin
                        timer <= 20'd0;
                        state <= ST_E_HOLD;
                    end else begin
                        timer <= timer + 20'd1;
                    end
                end

                // 9. Tiempo de retención (Hold) tras bajar E
                ST_E_HOLD: begin
                    lcd_e <= 1'b0;
                    timer <= 20'd0;
                    state <= ST_WAIT_DONE;
                end

                // 10. Espera de ejecución interna de la LCD
                ST_WAIT_DONE: begin
                    lcd_e <= 1'b0;
                    if (!rs_reg && (db_reg == 8'h01 || db_reg == 8'h02)) begin
                        // Clear Display (0x01) o Return Home (0x02): esperar 2 ms
                        if (timer >= CLEAR_WAIT - 1) begin
                            timer <= 20'd0;
                            state <= next_after_send;
                        end else begin
                            timer <= timer + 20'd1;
                        end
                    end else begin
                        // Carácter o comando rápido: esperar 51.2 us
                        if (timer >= CMD_WAIT - 1) begin
                            timer <= 20'd0;
                            state <= next_after_send;
                        end else begin
                            timer <= timer + 20'd1;
                        end
                    end
                end

                default: state <= ST_IDLE;
            endcase
        end
    end

endmodule