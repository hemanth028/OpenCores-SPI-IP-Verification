module spi_sva (
    input wire       clk_i,
    input wire       rst_i,

    // Wishbone interface
    input wire       cyc_i,
    input wire       stb_i,
    input wire       we_i,
    input wire       ack_o,
    input wire [7:0] dat_o,

    // SPI interface
    input wire       sck_o,

    // Internal DUT signals
    input wire [7:0] spcr,
    input wire [1:0] state,
    input wire [2:0] bcnt,
    input wire       ena,

    // added for mutation testing
    input wire       mosi_o,
    input wire [7:0] wfdout,
    input wire       wfempty,
    input wire       rfwe,
    input wire       tirq,
    input wire [7:0] sper
);

    default clocking def_clk @(posedge clk_i);
    endclocking
  
    // 1. ACK MUST NOT REMAIN HIGH FOR TWO CONSECUTIVE CYCLES

    property ack_one_cycle;
        ack_o |=> !ack_o;
    endproperty

    assert property (ack_one_cycle)
        else begin $error(
            "SVA ERROR: ACK remained HIGH for more than one clock cycle"
        );
			$display("TIME=%0t",$time);
		end


    // 2. WRITE ACCESS MUST EVENTUALLY GET ACK
    property write_en_ack;
        (cyc_i && stb_i && we_i) |-> ##[0:2] ack_o;
    endproperty

    assert property (write_en_ack)
        else begin $error(
            "SVA ERROR: Wishbone WRITE did not receive ACK"
        );	$display("TIME=%0t",$time);
	end


    // 3. READ ACCESS MUST EVENTUALLY GET ACK
    property read_gets_ack;
        (cyc_i && stb_i && !we_i) |-> ##[0:2] ack_o;
    endproperty

    assert property (read_gets_ack)
        else begin $error(
            "SVA ERROR: Wishbone READ did not receive ACK"
        );	$display("TIME=%0t",$time);
	end



    property sck_low_when_disabled;
        // 2 cycles, because dut clears sck one clock after spe goes low (also after reset)
        (!spcr[6] ##1 !spcr[6]) |-> ((sck_o === 1'b0) or (sck_o===1'bx));
    endproperty

    assert property (sck_low_when_disabled)
        else begin
			$display("TIME=%0t",$time);
			$error("SVA ERROR: SCK is HIGH while SPI is disabled");
		end

    // 5. WHEN SPI IS DISABLED, FSM MUST BE IDLE

    property fsm_idle_when_disabled;
        !spcr[6] |=>##[0:3] (state == 2'b00);
    endproperty

    assert property (fsm_idle_when_disabled)
        else begin $error(
            "SVA ERROR: SPI is disabled but FSM is not IDLE"
        );
				$display("TIME=%0t",$time);

		end
    // 6. READ DATA MUST NOT BE X/Z WHEN ACK IS HIGH

    property read_data_known;
        (ack_o && !we_i) |-> !$isunknown(dat_o);
    endproperty

    assert property (read_data_known)
        else begin $error(
            "SVA ERROR: DAT_O contains X/Z during READ ACK"
        );
			$display("TIME=%0t",$time);


		end

    property sck_stable_state01;
        (state == 2'b01 && !ena) |=> $stable(sck_o);
    endproperty

    assert property (sck_stable_state01)
        else begin $error(
            "SVA ERROR: SCK changed in STATE 01 while ENA=0"
        );
				$display("TIME=%0t",$time);

		end

    // 8. STATE 01 + ENA SHOULD TOGGLE SCK

    property sck_toggle_state01;
        (state == 2'b01 && ena) |=> (sck_o != $past(sck_o));
    endproperty

    assert property (sck_toggle_state01)
        else begin $error(
            "SVA ERROR: SCK did not toggle in STATE 01 when ENA=1"
        );
				$display("TIME=%0t",$time);
		end


    // 9. STATE 11 + ENA SHOULD TOGGLE SCK

    wire       spe  = spcr[6];
    wire       cpol = spcr[3];
    wire [1:0] icnt = sper[7:6];
    wire [3:0] espr = {sper[1:0], spcr[1:0]};

    // 11. MOSI must be the written byte, MSB first
    logic [7:0] exp_byte;
    always @(posedge clk_i) if (state == 2'b00 && !wfempty) exp_byte <= wfdout;

    assert property (disable iff (!rst_i || !spe)
        (state == 2'b11 && ena) |-> (mosi_o == exp_byte[bcnt]))
        else $error("SVA ERROR: MOSI bit does not match written byte (MSB first)");

    // 12. clock divider: ena spacing must follow the SPR/SPRE table
    function automatic int reload(input [3:0] e);
        case (e)
            0: return 0;   1: return 1;   2: return 3;    3: return 15;
            4: return 31;  5: return 7;   6: return 63;   7: return 127;
            8: return 255; 9: return 511; 10: return 1023; 11: return 2047;
            default: return -1;   // undefined rate, not checked
        endcase
    endfunction

    int gap; bit seen;                     
    always @(posedge clk_i)
        if (!rst_i || !spe || state == 2'b00) begin seen <= 0; gap <= 0; end
        else if (ena)                         begin seen <= 1; gap <= 0; end
        else                                  gap <= gap + 1;

    assert property (disable iff (!rst_i || !spe)
        (state inside {2'b01, 2'b11} && ena && seen && reload(espr) >= 0) |-> (gap == reload(espr)))
        else $error("SVA ERROR: SCK half period does not match SPR/SPRE divider");

    // 13. idle SCK level must equal CPOL
    assert property (disable iff (!rst_i || !spe)
        (state == 2'b00 && $past(state == 2'b00) && $past(wfempty) && $past(spe)) |-> (sck_o == $past(cpol)))
        else $error("SVA ERROR: idle SCK level does not equal CPOL");

    // 14. frame must be exactly 8 bits
    int shifts;
    always @(posedge clk_i)
        if (state == 2'b00)              shifts <= 0;
        else if (state == 2'b11 && ena)  shifts <= shifts + 1;

    assert property (disable iff (!rst_i || !spe) rfwe |-> (shifts == 8))
        else $error("SVA ERROR: frame length is not 8 bits");

    // 15. transfer interrupt: small reference model of the ICNT counter
    logic [1:0] ref_tcnt;
    always @(posedge clk_i)
        if (!spe)      ref_tcnt <= icnt;
        else if (rfwe) ref_tcnt <= (ref_tcnt == 0) ? icnt : ref_tcnt - 1;

    assert property (disable iff (!rst_i || !spe) tirq == (rfwe && ref_tcnt == 0))
        else $error("SVA ERROR: transfer interrupt (ICNT) does not match reference count");

endmodule
