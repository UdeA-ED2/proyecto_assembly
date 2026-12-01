`timescale 1ns / 1ps

module tb_riscv_fpu;

    // 1. Parámetros de reloj (50 MHz DE10-Lite) y límite de ciclos
    localparam time CLK_PERIOD = 20ns;
    localparam int  MAX_CYCLES = 2000;

    // 2. Señales del DUT y diagnóstico
    logic       clk;
    logic       nreset;
    logic [9:0] switches;
    logic [9:0] leds;

    int         cycle_count = 0;
    logic [9:0] prev_leds   = 10'bx;

    // 3. Instanciación del DUT (top.sv)
    top dut (
        .clk      (clk),
        .nreset   (nreset),
        .switches (switches),
        .leds     (leds)
    );

    // 4. Reloj de 50 MHz (periodo = 20 ns)
    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD / 2) clk = ~clk;
    end

    // 5. Monitor de progreso de pruebas en LEDs (0xFF20_0000)
    always @(posedge clk) begin
        if (nreset === 1'b1) begin
            if ((leds !== 10'bx) && (leds !== prev_leds)) begin
                $display("[Tiempo %0t | Ciclo %0d] LEDs = 0x%03h (%010b) -> %s",
                         $time, cycle_count, leds, leds, nombre_etapa(leds));
                prev_leds <= leds;
            end
        end
    end

    // Traduce cada patrón incremental de LEDs a la prueba correspondiente
    function automatic string nombre_etapa(input logic [9:0] val);
        case (val)
            10'h000: return "Inicio: LEDs apagados (0x000)";
            10'h001: return "OK Prueba 1: fmv.w.x y fmv.x.w";
            10'h003: return "OK Prueba 2: fcvt.s.w (+6 -> +6.0)";
            10'h007: return "OK Prueba 3: fcvt.s.w (-6 -> -6.0)";
            10'h00F: return "OK Prueba 4: fcvt.w.s (+2.5 -> 2)";
            10'h01F: return "OK Prueba 5: fcvt.w.s (-6.0 -> -6)";
            10'h03F: return "OK Prueba 6: fadd.s (+2.5 + -6.0 = -3.5)";
            10'h07F: return "OK Prueba 7: fsub.s (+2.5 - 6.0 = -3.5)";
            10'h0FF: return "OK Prueba 8: fmul.s (+2.5 * -6.0 = -15.0)";
            10'h1FF: return "OK Prueba 9: fdiv.s (-15.0 / 6.0 = -2.5)";
            10'h3FF: return "OK Prueba 10: fadd.s (+2.5 + -2.5 = 0.0) [COMPLETO]";
            default: return "ADVERTENCIA: Se salto un bit (alguna prueba intermedia fallo)";
        endcase
    endfunction

    // 6. Secuencia principal de simulación
    initial begin
        $display("-------------------------------------------------------------------------");
        $display(" INICIANDO SIMULACION - PROCESADOR RISC-V...");

        nreset   = 1'b0;
        switches = 10'b00_0000_0000;
        repeat (3) @(posedge clk);

        @(negedge clk);
        nreset = 1'b1;
        $display("[Tiempo %0t] Reset liberado. Ejecutando mem.mif...", $time);

        while (cycle_count < MAX_CYCLES) begin
            @(posedge clk);
            cycle_count++;

            if (leds === 10'h3FF) begin
                repeat (2) @(posedge clk);
                $display("-------------------------------------------------------------------------");
                $display(" BIEN! TODAS LAS 10 PRUEBAS RV32F APROBADAS EN EL CICLO %0d (%0t)", cycle_count, $time);
                $display("        LEDs = 0x3FF (10'b1111111111).");
                $display("-------------------------------------------------------------------------");
                $stop;
            end
        end

        $display("-------------------------------------------------------------------------");
        $display(" [FIN] Se alcanzaron %0d ciclos. Valor final en LEDs = 0x%03h (%010b)",
                 MAX_CYCLES, leds, leds);
        $display("-------------------------------------------------------------------------");
    end

endmodule