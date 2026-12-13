class spi_tx;
		
	rand bit [1:0] adr_i;
	rand bit [7:0] dat_i;
	rand bit       we_i;
//	rand int       idle_cycles; 
	
	bit [7:0] dat_o;
	bit [7:0] mosi_data;
	bit [7:0] miso_data;
	constraint addr_c{
		adr_i inside {2'b00, 2'b01, 2'b10, 2'b11};
	}
	constraint data_c {
    // SPCR : all four modes now, spe kept 1 here (spe=0 is done in bfm extra_access)
    if (adr_i == 2'b00) {
        dat_i[6]   == 1'b1;                      // SPE
        dat_i[7]   dist {1'b0:=3, 1'b1:=1};      // SPIE
        dat_i[5]   dist {1'b0:=3, 1'b1:=1};      // DWOM
        dat_i[3:2] inside {[0:3]};               // CPOL / CPHA
        dat_i[1:0] inside {[0:3]};               // SPR
    }
    // SPER : icnt + extended clock rate (mostly the fast ones so sim doesnt crawl)
    else if (adr_i == 2'b11) {
        dat_i[7:6] inside {[0:3]};               // ICNT
       // dat_i[5:2] == 4'b0000;
        dat_i[1:0] dist {2'd0:=5, 2'd1:=3, 2'd2:=2, 2'd3:=1};   // SPRE
    }
	}

	function void print(string name="spi_tx");
    $display("======================================");
    $display("\tComponent name = %0s", name);
    $display("\tADR_I = %02b", adr_i);
    $display("\tDAT_I = %02h", dat_i);
    $display("\tWE_I  = %0d", we_i);
    $display("\tDAT_O = %02h", dat_o);
    $display("\tMOSI  = %02h", mosi_data);
    $display("\tMISO  = %02h", miso_data);
    $display("======================================");
endfunction
	
endclass
