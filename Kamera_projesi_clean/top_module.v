module top_module(
    input wire clk_100mhz,
    output wire ov7670_xclk,
    input wire ov7670_pclk,
    input wire ov7670_vsync,
    input wire ov7670_href,
    input wire [1:0] ov7670_data, // [1]=D7, [0]=D6
    output wire ov7670_sioc,
    inout wire ov7670_siod,
    output wire led_test,         // LD0: VSYNC (Kalp Atýþý)
    output wire led_config_done,  // LD1: Ayar Tamam
    output wire led_d7,           // LD2: Görüntü (Parlaklýk)
    output wire led_d6            // LD3: Görüntü (Detay)
    );

    // 1. Saat Üreteci (25 MHz)
    reg [1:0] clk_divider = 0;
    always @(posedge clk_100mhz) clk_divider <= clk_divider + 1;
    wire clk_25mhz = clk_divider[1];
    assign ov7670_xclk = clk_25mhz;

    // 2. Kamera Ayar Modülü
    wire config_done;
    ov7670_controller camera_setup (
        .clk(clk_25mhz),
        .resend(1'b0),
        .config_finished(config_done),
        .sioc(ov7670_sioc),
        .siod(ov7670_siod)
    );

    // 3. LED Göstergeleri
    assign led_test = ov7670_vsync;       // LD0: Sürekli yanýp sönmeli (Kamera canlý)
    assign led_config_done = config_done; // LD1: Sabit yanmalý (Ayar bitti)
    
    // 4. CANLI GÖRÜNTÜ TESTÝ
    // Eðer href (satýr geçerli) ise veriyi LED'e bas, yoksa söndür.
    assign led_d7 = ov7670_href ? ov7670_data[1] : 1'b0; // LD2
    assign led_d6 = ov7670_href ? ov7670_data[0] : 1'b0; // LD3

endmodule