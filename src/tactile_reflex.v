// tactile_reflex.v
// Reflex-Chip fuer Tastsensoren: erkennt Rutschen (Slip) und loest in
// wenigen Taktzyklen einen Griff-Verstaerkungs-Reflex aus, ohne den Hauptrechner.
//
// Prinzip: Beim Rutschen entstehen hochfrequente Mikro-Vibrationen im
// Drucksignal. Pro Taxel wird die Differenz zum letzten Sample gebildet
// (Hochpass), die Betraege werden aufsummiert (Vibrationsenergie).
// Ist Kontakt vorhanden und die Energie ueber der Schwelle -> Reflex.
//
// Latenz: 3 Takte nach sample_valid (bei 50 MHz = 60 ns).
// Parametrisch, damit er auf FPGA (viele Taxel) und spaeter als
// Tiny-Tapeout-Tile (wenige Taxel) laufen kann.

module tactile_reflex #(
    parameter N_TAXEL = 4,     // Anzahl Tastpunkte
    parameter W       = 8,     // Bits pro Drucksample
    parameter HOLD    = 16     // Reflex bleibt so viele Samples aktiv
) (
    input  wire                 clk,
    input  wire                 rst_n,
    input  wire                 sample_valid,          // 1 Takt: neue Samples da
    input  wire [N_TAXEL*W-1:0] pressure,              // alle Taxel parallel
    input  wire [W+3:0]         slip_threshold,        // Schwelle Vibrationsenergie
    input  wire [W+3:0]         contact_threshold,     // Mindestkraft = Kontakt
    output reg                  contact,               // Objekt beruehrt
    output reg                  slip_reflex,           // RUTSCHEN -> fester greifen
    output reg  [W+3:0]         vib_energy             // zur Diagnose
);

    localparam SW = W + 4;     // Summenbreite (reicht bis 16 Taxel)

    reg [W-1:0] prev   [0:N_TAXEL-1];
    reg [SW-1:0] sum_delta, sum_force;
    reg signed [SW:0] net_delta;      // vorzeichenbehaftete Summe der Aenderungen
    reg stage1_valid, stage2_valid;
    reg [7:0] hold_cnt;

    integer i;
    reg [W-1:0] cur;
    reg [W-1:0] d;
    reg [SW-1:0] acc_d, acc_f;
    reg signed [SW:0] acc_n;

    // Stufe 1: Differenz + Summe (kombinatorisch, dann registriert)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sum_delta    <= 0;
            net_delta    <= 0;
            sum_force    <= 0;
            stage1_valid <= 1'b0;
            for (i = 0; i < N_TAXEL; i = i + 1) prev[i] <= 0;
        end else begin
            stage1_valid <= sample_valid;
            if (sample_valid) begin
                acc_d = 0;
                acc_f = 0;
                acc_n = 0;
                for (i = 0; i < N_TAXEL; i = i + 1) begin
                    cur = pressure[i*W +: W];
                    d   = (cur > prev[i]) ? (cur - prev[i]) : (prev[i] - cur);
                    acc_d = acc_d + d;
                    acc_f = acc_f + cur;
                    acc_n = acc_n + $signed({1'b0,cur}) - $signed({1'b0,prev[i]});
                    prev[i] <= cur;
                end
                sum_delta <= acc_d;
                sum_force <= acc_f;
                net_delta <= acc_n;
            end
        end
    end

    // Stufe 2: Vergleiche
    reg contact_n, slip_n, prev_contact;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            contact_n    <= 1'b0;
            slip_n       <= 1'b0;
            prev_contact <= 1'b0;
            vib_energy   <= 0;
            stage2_valid <= 1'b0;
        end else begin
            stage2_valid <= stage1_valid;
            if (stage1_valid) begin
                vib_energy <= sum_delta;
                contact_n    <= (sum_force >= contact_threshold);
                prev_contact <= (sum_force >= contact_threshold);
                // Kontakt-Beginn (Kraftsprung) ist kein Rutschen:
                // nur auswerten, wenn schon im Sample davor Kontakt war.
                // Rutschen = viel Vibration, aber (fast) kein Netto-Kraftanstieg.
                // Ein gleichsinniger Kraftanstieg (Anfassen, Zudruecken) ist kein Rutschen.
                slip_n     <= (sum_force >= contact_threshold) && prev_contact &&
                              (sum_delta >= slip_threshold) &&
                              (((net_delta < 0) ? -net_delta : net_delta) < {1'b0, sum_delta[SW-1:1]});
            end
        end
    end

    // Stufe 3: Ausgang mit Haltezeit (Reflex nicht flackern lassen)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            contact     <= 1'b0;
            slip_reflex <= 1'b0;
            hold_cnt    <= 0;
        end else if (stage2_valid) begin
            contact <= contact_n;
            if (slip_n) begin
                slip_reflex <= 1'b1;
                hold_cnt    <= HOLD[7:0];
            end else if (hold_cnt != 0) begin
                hold_cnt <= hold_cnt - 1'b1;
                if (hold_cnt == 1) slip_reflex <= 1'b0;
            end else begin
                slip_reflex <= 1'b0;
            end
        end
    end

endmodule
