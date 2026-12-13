class spi_bfm;

    spi_tx tx;
    virtual spi_intf vif;
	bit [7:0] slave_data;
    function new();
        vif = top.pif;
    endfunction
	
	   bit dat_o_flag=1'b0;
	   bit fifo_write_done;
	   int itr=0;          // iteration counter, used to pick the extra accesses
	   task run();
		repeat(spi_common::count)begin
	    fifo_write_done = 1'b0;
		dat_o_flag=1'b0;
	    //fork
	      //  begin
	            repeat(3) begin
	                tx = new();
	                gen2bfm.get(tx);
	                drive_tx(tx);
	            end
	       // end
	
	  //      begin
				//wait(vif.sck_o);
			
	            spi_drive();
				read_rx_fifo();
			
				tx.print("BFM");
				extra_access();          
				spi_common::iter=1;      // moved here from read_rx_fifo, gen starts next round after the extras
	    //    end
	  //  join	
	 end
endtask

    task drive_tx(spi_tx tx);
		spi_common::ack_signal=1;
        @(vif.bfm_cb);
		
        vif.bfm_cb.cyc_i <= 1'b1;
        vif.bfm_cb.stb_i <= 1'b1;
        vif.bfm_cb.adr_i <= tx.adr_i;
        vif.bfm_cb.we_i  <= tx.we_i;
        vif.bfm_cb.dat_i <= tx.dat_i;
		
        // Wait for DUT acknowledgement
        wait(vif.bfm_cb.ack_o);
		spi_common::ack_signal=vif.bfm_cb.ack_o;
		tx.print("BFM");
		if ((tx.adr_i == 2'b10) && (tx.we_i == 1'b1))
       		 fifo_write_done = 1'b1;

 	        // End of Wishbone transaction
      //  @(vif.bfm_cb);
		
        vif.bfm_cb.cyc_i <= 1'b0;
        vif.bfm_cb.stb_i <= 1'b0;
      //  vif.bfm_cb.adr_i <= 2'b00;
        vif.bfm_cb.we_i  <= 1'b0;
    //    vif.bfm_cb.dat_i <= 8'h00;
	
        $display("BFM: adr=%b we=%b data=%h time=%0t fifo_done=%0d",tx.adr_i, tx.we_i, tx.dat_i, $time,fifo_write_done);

    endtask
	
	 task spi_drive();
		bit cpol, cpha, flip;

        $display("SPI BFM: Waiting for DUT to start SPI transfer");

		wait(fifo_write_done ||vif.sck_o);
        $display("SPI BFM: SPI transfer started at time=%0t",$time);
		$display("wfempty=%0d",$root.top.dut.wfempty);
		tx.mosi_data = 8'h00;
		slave_data =$urandom;
		vif.miso_i = slave_data[7];
		tx.miso_data=8'h00;
		fifo_write_done=0;

		cpol = $root.top.dut.cpol;
		cpha = $root.top.dut.cpha;
		
		flip = cpol ^ cpha;
		$display("SPI CONFIG: CPOL=%0d CPHA=%0d",cpol,cpha);

        for(int i=0;i<8;i++) begin
			$display("time=%0t",$time);

			spi_common::mon_start=1;
			if (flip) @(negedge vif.sck_o);
			else      @(posedge vif.sck_o);
			tx.mosi_data = {tx.mosi_data[6:0], vif.mosi_o};
			tx.miso_data = {tx.miso_data[6:0], vif.miso_i};

			// cpha=1 : the dut takes the last bit with no extra sck edge, so nothing to wait for
			if (!(cpha && i==7)) begin
				if (flip) @(posedge vif.sck_o);
				else      @(negedge vif.sck_o);
				slave_data = {slave_data[6:0], 1'b0};
				vif.miso_i = slave_data[7];
			end
			$display("SPI BFM: SCK=%b MOSI=%b MISO=%b time=%0t",vif.sck_o,vif.mosi_o,vif.miso_i,$time);
		end
		// let the dut finish and push the byte into the rx fifo
		wait(!$root.top.dut.rfempty);
		dat_o_flag=1'b1;
	  spi_common::mon_start=0;

    endtask

	task read_rx_fifo();
	
	wait(dat_o_flag);
	 dat_o_flag=1'b0;
  	  
    vif.bfm_cb.cyc_i <= 1'b1;
    vif.bfm_cb.stb_i <= 1'b1;
    vif.bfm_cb.adr_i <= 2'b10;       
	vif.bfm_cb.we_i  <= 1'b0;
    //vif.bfm_cb.dat_i <= 8'h00;
//	 @(vif.bfm_cb);

    wait (vif.ack_o);
    tx.dat_o = vif.dat_o;
	
    $display("BFM READ: DAT_O = %h time=%0t",tx.dat_o,$time);

    @(vif.bfm_cb);

   vif.bfm_cb.cyc_i <= 1'b0;
   vif.bfm_cb.stb_i <= 1'b0;
   vif.bfm_cb.we_i  <= 1'b0;
   vif.bfm_cb.dat_i <= 8'hxx;
endtask

	// plain wishbone access, does not touch ack_signal so the wishbone monitor count stays same
	task wb_access(bit [1:0] adr, bit we, bit [7:0] dat, output bit [7:0] rdat);
		@(vif.bfm_cb);
		vif.bfm_cb.cyc_i <= 1'b1;
		vif.bfm_cb.stb_i <= 1'b1;
		vif.bfm_cb.adr_i <= adr;
		vif.bfm_cb.we_i  <= we;
		vif.bfm_cb.dat_i <= dat;
		wait(vif.bfm_cb.ack_o);
		rdat = vif.bfm_cb.dat_o;
		vif.bfm_cb.cyc_i <= 1'b0;
		vif.bfm_cb.stb_i <= 1'b0;
		vif.bfm_cb.we_i  <= 1'b0;
	endtask

	task extra_access();
		bit [7:0] rd;
		itr++;

		wb_access(2'b00,1'b0,8'h00,rd);
		wb_access(2'b01,1'b0,8'h00,rd);
		wb_access(2'b11,1'b0,8'h00,rd);
		wb_access(2'b01,1'b1,8'($urandom_range(0,3) << 6),rd);  
		if (itr%4==0) fifo_burst();

		if (itr%7==0) begin
			wb_access(2'b00,1'b1,8'h10,rd);
			wb_access(2'b01,1'b0,8'h00,rd);
		end

		// mid run reset
		if (itr%11==0) begin
			$root.top.rst_i = 1'b0;
			repeat(2) @(vif.bfm_cb);
			$root.top.rst_i = 1'b1;
			repeat(2) @(vif.bfm_cb);
		end
	endtask

	task wait_spi_idle();
		repeat(4) @(vif.bfm_cb);
		wait($root.top.dut.wfempty && $root.top.dut.state==2'b00);
		repeat(6) @(vif.bfm_cb);
	endtask

	task drain_rx();
		bit [7:0] rd;
		repeat(2) @(vif.bfm_cb);
		while(!$root.top.dut.rfempty) begin
			wb_access(2'b10,1'b0,8'h00,rd);
			repeat(2) @(vif.bfm_cb);
		end
	endtask

	task fifo_burst();
		bit [7:0] rd;
		spi_common::burst=1;
		wb_access(2'b00,1'b1,8'h53,rd);          // spe=1, cpol=0, cpha=0, spr=3 (slow)
		repeat(4) wb_access(2'b10,1'b1,$urandom,rd);
		wait_spi_idle();
		wb_access(2'b01,1'b0,8'h00,rd);
		drain_rx();

		repeat(5) wb_access(2'b10,1'b1,$urandom,rd);
		wb_access(2'b01,1'b0,8'h00,rd);
		// 6th byte -> write fifo overrun (wfov / wcol)
		wb_access(2'b10,1'b1,$urandom,rd);
		wait_spi_idle();
		wb_access(2'b01,1'b0,8'h00,rd);          // wcol visible
		wb_access(2'b01,1'b1,8'hC0,rd);          // clear it
		drain_rx();   // drain rx fifo
		spi_common::burst=0;
	endtask

endclass
