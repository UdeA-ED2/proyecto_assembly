
module clk_divider #(
    parameter int F_CLK = 50_000_000,                  // Frecuencia de entrada (50 MHz en DE10-Lite)
    parameter int F_OUT = 3125000                      // Frecuencia deseada en Hz (ej. 320ns)
)(
    input  logic clk,                                  // Reloj principal de la FPGA (Pin P11)
    input  logic reset,                                // Reset síncrono activo en alto (1)
    output logic clk_out                               // Reloj dividido de salida
);

    // Cantidad de ciclos de clk para medio período de clk_out
    localparam int HALF_PERIOD = F_CLK / (2 * F_OUT);
    localparam int MAX_COUNT   = HALF_PERIOD - 1;
    localparam int WIDTH       = $clog2(HALF_PERIOD);  // Bits mínimos necesarios para contar

    logic [WIDTH-1:0] count;                           // Registro contador

    always_ff @(posedge clk) begin
        if (reset) begin                               // Si reset = 1, reinicia contador y salida
            count   <= '0;
            clk_out <= 1'b0;
        end
        else if (count == MAX_COUNT[WIDTH-1:0]) begin  // Al llegar al límite de medio período...
            count   <= '0;                             // ...reinicia la cuenta a 0
            clk_out <= ~clk_out;                       // ...e invierte el estado de la salida
        end
        else begin
            count   <= count + 1'b1;                   // En cualquier otro ciclo, incrementa en 1
        end
    end

endmodule