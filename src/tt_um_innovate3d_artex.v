// Artex - Tiny-Tapeout-Wrapper (Innovate3D-Labs) fuer den Tast-Reflex-Kern (tactile_reflex.v)
//
// Pins:
//   ui_in[0]  SCK   (SPI Mode 0, max. clk/4)
//   ui_in[1]  MOSI
//   ui_in[2]  CS_N  (aktiv low)
//   uo_out[0] contact       Objekt beruehrt
//   uo_out[1] slip_reflex   Rutschen erkannt -> fester greifen
//   uo_out[2] frame_error   Frame hatte nicht 40 Bit
//   uo_out[7:3] 0
//   uio_out[7:0] vib_energy[11:4]  (Diagnose, alle uio sind Ausgaenge)
//
// Frame (40 Bit, MSB zuerst), CS_N low waehrend des Frames:
//   [39:32] Befehl: 0x01 = Sample, 0x02 = slip_threshold, 0x03 = contact_threshold
//   [31:0]  Sample: Taxel3 Taxel2 Taxel1 Taxel0 (je 8 Bit)
//           Schwellen: [11:0] = Wert
// Wirksam bei steigender Flanke von CS_N.

`default_nettype none

// Silizium-Logo (nur Metall, keine Funktion) - siehe macros/ und tools/make_logo.py
(* blackbox, keep *)
module artex_logo ();
endmodule

module tt_um_innovate3d_artex (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);
    (* keep *) artex_logo logo ();

    // ---- Eingaenge synchronisieren ----
    reg [2:0] sck_s, mosi_s, cs_s;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sck_s <= 3'b000; mosi_s <= 3'b000; cs_s <= 3'b111;
        end else begin
            sck_s  <= {sck_s[1:0],  ui_in[0]};
            mosi_s <= {mosi_s[1:0], ui_in[1]};
            cs_s   <= {cs_s[1:0],   ui_in[2]};
        end
    end
    wire sck_rise = (sck_s[2:1] == 2'b01);
    wire cs_rise  = (cs_s[2:1]  == 2'b01);
    wire cs_low   = ~cs_s[1];
    wire mosi     = mosi_s[1];

    // ---- Schieberegister ----
    reg [39:0] shreg;
    reg [6:0]  bitcnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            shreg <= 40'd0; bitcnt <= 7'd0;
        end else if (!cs_low && !cs_rise) begin
            bitcnt <= 7'd0;
        end else if (cs_low && sck_rise) begin
            shreg  <= {shreg[38:0], mosi};
            if (bitcnt != 7'd127) bitcnt <= bitcnt + 1'b1;
        end
    end

    // ---- Frame auswerten bei CS-Anstieg ----
    reg [11:0] slip_thr, contact_thr;
    reg [31:0] pressure;
    reg        sample_valid, frame_error;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            slip_thr     <= 12'd40;
            contact_thr  <= 12'd100;
            pressure     <= 32'd0;
            sample_valid <= 1'b0;
            frame_error  <= 1'b0;
        end else begin
            sample_valid <= 1'b0;
            if (cs_rise) begin
                if (bitcnt != 7'd40) begin
                    frame_error <= 1'b1;
                end else begin
                    frame_error <= 1'b0;
                    case (shreg[39:32])
                        8'h01: begin pressure <= shreg[31:0]; sample_valid <= 1'b1; end
                        8'h02: slip_thr    <= shreg[11:0];
                        8'h03: contact_thr <= shreg[11:0];
                        default: frame_error <= 1'b1;
                    endcase
                end
            end
        end
    end

    // ---- Reflex-Kern ----
    wire        contact, slip_reflex;
    wire [11:0] vib_energy;
    tactile_reflex #(.N_TAXEL(4), .W(8), .HOLD(16)) core (
        .clk(clk), .rst_n(rst_n),
        .sample_valid(sample_valid), .pressure(pressure),
        .slip_threshold(slip_thr), .contact_threshold(contact_thr),
        .contact(contact), .slip_reflex(slip_reflex), .vib_energy(vib_energy));

    assign uo_out  = {5'b0, frame_error, slip_reflex, contact};
    assign uio_out = vib_energy[11:4];
    assign uio_oe  = 8'hFF;

    wire _unused = &{ena, uio_in, ui_in[7:3], 1'b0};
endmodule
