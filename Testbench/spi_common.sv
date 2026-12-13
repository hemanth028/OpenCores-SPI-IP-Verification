mailbox gen2bfm=new();
mailbox mon2cov=new();
mailbox mon2sbd=new();
mailbox mon_wish2cov=new();


class spi_common;
	
	function new();
	endfunction
	
	static int match;
	static int mismatch;
	static int count=150;
	static int ack_signal;
	static int iter=1;
	static int mon_start=0;
	static bit burst=0;   // 1 while bfm is doing the extra fifo fill, monitor ignores it


	
endclass
