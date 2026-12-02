module keypad_ctrl #(
    parameter int SCAN_MAX     = 3125,   // 3125 * 320 ns = 1.0 ms por columna. Cuantos ciclos de reloj dura cada columna activa
    parameter int DEBOUNCE_MAX = 62500   // 62500 * 320 ns = 20.0 ms antirebote
)(
    input  logic       clk,			//Reloj del sistema top
    input  logic       reset,
    input  logic [3:0] rows,       // Entradas de filas activo en bajo
    output logic [3:0] cols,       // Salidas de columnas (escaneo activo en bajo)
    input  logic       ack,        // Pulso del CPU al escribir en 0xFF20_0084
    output logic [8:0] key_data    // {key_valid, ascii_code[7:0]}
);

    logic [1:0]  col_idx;		//Índice de la columna activa (0, 1, 2 o 3).
    logic [15:0] scan_cnt;		//Contador para medir los 3125 ciclos (1ms) entre cambios de columna.
    logic [19:0] db_cnt;  //contara cuantos ciclos de reloj lleva la tecla estable
    logic        key_locked; //(1 bit): Bandera interna de bloqueo. Evita que una misma tecla siga disparando eventos mientras mantienes el dedo presionado o mientras rebota al soltarla.
    logic        key_valid;		//Vale 1 cuando hay una tecla nueva validada esperando ser leída por el procesador; vuelve a 0 cuando llega ack = 1 o reset = 1.
    logic [7:0]  key_code; //guarda codigo ascii de la ultima tecla valida
    logic [7:0]  decoded_ascii;

    // Salida combinada hacia mem.sv: bit[8] = bandera nueva tecla, bits[7:0] = ASCII
    assign key_data = {key_valid, key_code};

    // Activación de una columna en bajo a la vez
    always_comb begin
        case (col_idx)
            2'd0:    cols = 4'b1110; // Columna 0: 1, 4, 7, *
            2'd1:    cols = 4'b1101; // Columna 1: 2, 5, 8, 0
            2'd2:    cols = 4'b1011; // Columna 2: 3, 6, 9, #
            2'd3:    cols = 4'b0111; // Columna 3: A(+), B(-), C(*), D(/)
            default: cols = 4'b1111;
        endcase
    end

    // Decodificador combinacional {col_idx, rows} -> Carácter ASCII
    always_comb begin
        decoded_ascii = 8'h00;
        case (col_idx)
            2'd0: begin
                case (rows)
                    4'b1110: decoded_ascii = 8'd49; // '1'
                    4'b1101: decoded_ascii = 8'd52; // '4'
                    4'b1011: decoded_ascii = 8'd55; // '7'
                    4'b0111: decoded_ascii = 8'd46; // '*' -> '.' (punto decimal)
                    default: decoded_ascii = 8'h00;
                endcase
            end
            2'd1: begin
                case (rows)
                    4'b1110: decoded_ascii = 8'd50; // '2'
                    4'b1101: decoded_ascii = 8'd53; // '5'
                    4'b1011: decoded_ascii = 8'd56; // '8'
                    4'b0111: decoded_ascii = 8'd48; // '0'
                    default: decoded_ascii = 8'h00;
                endcase
            end
            2'd2: begin
                case (rows)
                    4'b1110: decoded_ascii = 8'd51; // '3'
                    4'b1101: decoded_ascii = 8'd54; // '6'
                    4'b1011: decoded_ascii = 8'd57; // '9'
                    4'b0111: decoded_ascii = 8'd61; // '#' -> '=' (igual)
                    default: decoded_ascii = 8'h00;
                endcase
            end
            2'd3: begin
                case (rows)
                    4'b1110: decoded_ascii = 8'd43; // 'A' -> '+' (suma)
                    4'b1101: decoded_ascii = 8'd45; // 'B' -> '-' (resta)
                    4'b1011: decoded_ascii = 8'd42; // 'C' -> '*' (multiplicación)
                    4'b0111: decoded_ascii = 8'd47; // 'D' -> '/' (división)
                    default: decoded_ascii = 8'h00;
                endcase
            end
        endcase
    end

    // Máquina secuencial de escaneo, antirebote y handshake con el procesador
    always_ff @(posedge clk) begin
        if (reset) begin //Si presiono el reset todo se pone en 0
            col_idx    <= 2'd0;
            scan_cnt   <= 16'd0;
            db_cnt     <= 20'd0;
            key_locked <= 1'b0;
            key_valid  <= 1'b0;
            key_code   <= 8'h00;
        end else begin
            // El procesador confirma lectura escribiendo en 0xFF20_0084
            if (ack)
                key_valid <= 1'b0;

            if (rows == 4'b1111) begin
                // Ninguna tecla presionada en la columna actual
                if (key_locked) begin
                    // Esperar 20 ms sin rebote al soltar antes de desbloquear
                    if (db_cnt >= DEBOUNCE_MAX - 1) begin
                        key_locked <= 1'b0;
                        db_cnt     <= 20'd0;
                    end else begin
                        db_cnt <= db_cnt + 20'd1;
                    end
                end else begin
					//..................
                    db_cnt <= 20'd0;
                    // Avanzar a la siguiente columna cada 1 ms
                    if (scan_cnt >= SCAN_MAX - 1) begin
                        scan_cnt <= 16'd0;
                        col_idx  <= col_idx + 2'd1;
                    end else begin
                        scan_cnt <= scan_cnt + 16'd1;
                    end
						end
					//-------------
            end else begin // Else del if (rows == 4'b1111)
                // Se detectó una tecla presionada (al menos una fila en 0):
                // congelar col_idx y validar estabilidad durante 20 ms
                scan_cnt <= 16'd0;
                if (!key_locked) begin
                    if (db_cnt >= DEBOUNCE_MAX - 1) begin
                        if (decoded_ascii != 8'h00) begin
                            key_code   <= decoded_ascii;
                            key_valid  <= 1'b1;
                            key_locked <= 1'b1;
                        end
                        db_cnt <= 20'd0;
                    end else begin
                        db_cnt <= db_cnt + 20'd1;
								
                    end // Fin del if/else de db_cnt al presionar
               
					end else begin // Else del if (!key_locked)
                    db_cnt <= 20'd0;
					end // Fin del if/else de key_locked al presionar
			  end // Fin del if/else de rows
		 end // Fin del if/else de reset
	end // Fin del always_ff

endmodule