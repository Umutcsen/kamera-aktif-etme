module ov7670_controller(
    input wire clk,           // 25 MHz olmalý
    input wire resend,        // Yeniden baþlatma sinyali
    output wire config_finished, // Ayar bitti ýþýðý
    output wire sioc,         // I2C Clock
    inout wire siod           // I2C Data
    );

    reg [15:0] command;
    reg finished = 0;
    reg taken = 0;
    reg send = 0;
    wire taken_signal;

    // Komut Listesi (Register Adresi + Deðer)
    reg [7:0] reg_addr;
    reg [7:0] reg_val;
    reg [7:0] command_index = 0;

    assign config_finished = finished;

    // Basit I2C Gönderici (Bit-banging)
    i2c_sender sender_inst (
        .clk(clk),
        .sioc(sioc),
        .siod(siod),
        .taken(taken_signal),
        .send(send),
        .id(8'h42), // OV7670 Yazma Adresi
        .reg_addr(reg_addr),
        .value(reg_val)
    );

    always @(posedge clk) begin
        taken <= taken_signal;
        if (resend) begin
            finished <= 0;
            command_index <= 0;
            send <= 0;
        end else if (~finished) begin
            if (taken) begin
                send <= 0; // Bir önceki komut alýndý, bekle
            end else if (~send) begin
                // Yeni komutu hazýrla
                case (command_index)
                    0:  {reg_addr, reg_val} <= 16'h1280; // COM7 - Reset
                    1:  {reg_addr, reg_val} <= 16'h1204; // COM7 - RGB Çýktý
                    2:  {reg_addr, reg_val} <= 16'h1101; // CLKRC - Clock Bölücü
                    3:  {reg_addr, reg_val} <= 16'h40D0; // COM15 - RGB565 Ayarý
                    4:  {reg_addr, reg_val} <= 16'h0C00; // COM3 - Ölçekleme kapalý
                    5:  {reg_addr, reg_val} <= 16'h3E00; // COM14 - Ölçekleme
                    6:  {reg_addr, reg_val} <= 16'h8C00; // RGB444 kapat
                    7:  {reg_addr, reg_val} <= 16'h0400; // COM1 - Varsayýlan
                    8:  {reg_addr, reg_val} <= 16'h4010; // COM15 - Tekrar RGB565 Range 00-FF
                    // Buraya daha fazla ayar eklenebilir
                    default: finished <= 1; // Liste bitti
                endcase
                
                if (command_index < 9) begin
                    send <= 1; // Gönder emri ver
                    command_index <= command_index + 1;
                end
            end
        end
    end
endmodule

// --- Yardýmcý Modül: I2C Sinyal Üretici ---
module i2c_sender(
    input wire clk,
    output wire sioc,
    inout wire siod,
    output reg taken,
    input wire send,
    input wire [7:0] id,
    input wire [7:0] reg_addr,
    input wire [7:0] value
    );
    
    reg [31:0] data = 0;
    reg [6:0] divider = 0;
    reg [5:0] step = 0;
    reg siod_dir = 0;
    reg siod_out = 1;
    
    assign sioc = (step == 0 || step == 30) ? 1'b1 : ~divider[6];
    assign siod = siod_dir ? siod_out : 1'bz;

    always @(posedge clk) begin
        if (send) begin
            divider <= divider + 1;
            if (divider == 7'b1111111) begin
                case (step)
                    0: begin // Baþlangýç (Start Bit)
                        data <= {id, 1'b1, reg_addr, 1'b1, value, 1'b1};
                        siod_dir <= 1; siod_out <= 0; step <= 1; taken <= 0;
                    end
                    29: begin // Bitiþ (Stop Bit)
                         siod_out <= 0; step <= 30; 
                    end
                    30: begin // Stop Bit Yükseliyor
                         siod_out <= 1; step <= 0; taken <= 1;
                    end
                    default: begin // Veri Gönderimi
                        if (~divider[6]) begin // Clock Düþükken veri deðiþtir
                            if ((step - 1) % 9 == 8) begin // ACK/NACK zamaný
                                siod_dir <= 0; // Okuma modu
                            end else begin
                                siod_dir <= 1; 
                                siod_out <= data[29]; // MSB'den gönder
                                data <= {data[28:0], 1'b0};
                            end
                        end
                        if (divider[6]) step <= step + 1; // Clock Yüksek
                    end
                endcase
            end
        end else begin
            divider <= 0; step <= 0; siod_dir <= 0; taken <= 0;
        end
    end
endmodule