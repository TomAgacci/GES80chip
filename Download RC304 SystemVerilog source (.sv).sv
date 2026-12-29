// GES80-P Rev 1.0 RC23 quantitative integration candidate consolidated single-file RTL
// Native core and Geoxel path; original expansion decoders incomplete.

// Native command integration prototype. All clients share one PAM controller.
module ges80_native_storage #(parameter PAW=26)(input logic clk,reset_n,power_good,
 input logic cmd_valid,output logic cmd_ready,input logic [3:0] cmd_op,
 input logic [31:0] a,b,c,output logic result_valid,input logic result_ready,
 output logic [63:0] result,output logic fault,
 input logic [15:0] req_valid,req_write,input logic [15:0][31:0] req_addr,input logic [15:0][7:0] req_data,
 output logic [15:0] req_ready,rsp_valid,rsp_fault,output logic [7:0] rsp_data,input logic [15:0] rsp_ready,
 output logic medium_request,medium_write,output logic [PAW-1:0] medium_address,output logic [3:0] medium_wstate,
 input logic medium_ready,medium_fault,input logic [31:0] pulse_width,pulse_reference);
logic [63:0] alu;logic alu_fault;
logic pv,pw,pr,rv,pf,rr;logic [31:0] pa;logic [7:0] wd,rd;
logic run;
assign run=reset_n & power_good;
ges80_quantitative_core core(cmd_op,a,b,c,alu,alu_fault);
assign cmd_ready=run && !result_valid;
always_ff @(posedge clk or negedge reset_n)begin
 if(!reset_n)begin result_valid<=0;result<=0;fault<=0;end
 else if(!power_good)begin result_valid<=0;result<=0;fault<=0;end
 else if(cmd_valid&&cmd_ready)begin result<=alu;fault<=alu_fault;result_valid<=1;end
 else if(result_ready)result_valid<=0;
end
pam_arbiter #(.N(16)) arb(.clk(clk),.reset_n(run),.req_valid(req_valid),.req_write(req_write),.req_addr(req_addr),.req_data(req_data),.req_ready(req_ready),.rsp_valid(rsp_valid),.rsp_fault(rsp_fault),.rsp_data(rsp_data),.rsp_ready(rsp_ready),.pam_valid(pv),.pam_write(pw),.pam_addr(pa),.pam_wdata(wd),.pam_ready(pr),.pam_rsp_valid(rv),.pam_fault(pf),.pam_rdata(rd),.pam_rsp_ready(rr));
pam_controller #(.PAW(PAW)) storage(.clk(clk),.reset_n(run),.power_good(power_good),.pam_valid(pv),.pam_write(pw),.pam_addr(pa),.pam_wdata(wd),.pam_ready(pr),.pam_rsp_valid(rv),.pam_fault(pf),.pam_rdata(rd),.pam_rsp_ready(rr),.medium_request(medium_request),.medium_write(medium_write),.medium_address(medium_address),.medium_wstate(medium_wstate),.medium_ready(medium_ready),.medium_fault(medium_fault),.pulse_width(pulse_width),.pulse_reference(pulse_reference));
endmodule


module ges80_quantitative_core(input logic [3:0] op,input logic [31:0] a,b,c,output logic [63:0] result,output logic fault);
always_comb begin result=0;fault=0; case(op)
0:result={32'b0,a}+{32'b0,b};
1:result={32'b0,a}-{32'b0,b};
2:result=64'(a)*64'(b);
3:if(b==0)fault=1;else result=a/b;
4:result=a&b;5:result=a|b;6:result=a^b;
7:result=a<<b[4:0];8:result=a>>b[4:0];
9:result=64'(a)*64'(b)+64'(c);
10:result=(a+b*c)&32'hff;
11:result=(a^b)&32'hff;
12:if(b>7)fault=1;else result=128>>b;
default:fault=1;endcase end
endmodule


// GES80-P Rev 0.32: one outstanding transaction, fair round robin.
// All clients must be in clk domain. Valid held until ready.
module pam_arbiter #(parameter int N=6, AW=32, DW=8,
 parameter int IW=(N>1?$clog2(N):1))(
 input logic clk,reset_n,
 input logic [N-1:0] req_valid,req_write,
 input logic [N-1:0][AW-1:0] req_addr,
 input logic [N-1:0][DW-1:0] req_data,
 output logic [N-1:0] req_ready,
 output logic [N-1:0] rsp_valid,rsp_fault,
 output logic [DW-1:0] rsp_data,
 input logic [N-1:0] rsp_ready,
 output logic pam_valid,pam_write,
 output logic [AW-1:0] pam_addr,
 output logic [DW-1:0] pam_wdata,
 input logic pam_ready,pam_rsp_valid,pam_fault,
 input logic [DW-1:0] pam_rdata,
 output logic pam_rsp_ready);
 typedef enum logic [1:0] {IDLE,SEND,WAIT_RSP,RETURN_RSP} state_t;
 state_t state;
 logic [IW-1:0] next_rr,owner,choice;
 logic found; integer k,idx;
 logic fault_q; logic [DW-1:0] data_q;
 always_comb begin
   found=0;choice=0;idx=0;
   for(k=0;k<N;k=k+1) begin
     idx=int'(next_rr)+k; if(idx>=N) idx=idx-N;
     if(!found && req_valid[idx]) begin found=1;choice=IW'(idx);end
   end
   req_ready='0;rsp_valid='0;rsp_fault='0;
   pam_valid=0;pam_rsp_ready=0;rsp_data=data_q;
   if(reset_n) case(state)
     IDLE: if(found) req_ready[choice]=1;
     SEND: pam_valid=1;
     WAIT_RSP: pam_rsp_ready=1;
     RETURN_RSP: begin rsp_valid[owner]=1;rsp_fault[owner]=fault_q;end
     default: ;
   endcase
 end
 always_ff @(posedge clk or negedge reset_n) begin
   if(!reset_n) begin state<=IDLE;next_rr<=0;owner<=0;
     pam_write<=0;pam_addr<=0;pam_wdata<=0;fault_q<=0;data_q<=0;
   end else case(state)
     IDLE: if(found) begin
       owner<=choice;pam_write<=req_write[choice];
       pam_addr<=req_addr[choice];pam_wdata<=req_data[choice];state<=SEND;
     end
     SEND: if(pam_ready) state<=WAIT_RSP;
     WAIT_RSP: if(pam_rsp_valid) begin data_q<=pam_rdata;fault_q<=pam_fault;state<=RETURN_RSP;end
     RETURN_RSP: if(rsp_ready[owner]) begin
       next_rr<=(owner==IW'(N-1))?'0:owner+1'b1;state<=IDLE;
     end
     default: state<=IDLE;
   endcase
 end
endmodule


module pam_controller #(parameter PAW=26)(
 input logic clk,reset_n,power_good,pam_valid,pam_write,
 input logic [31:0] pam_addr,input logic [7:0] pam_wdata,
 output logic pam_ready,pam_rsp_valid,pam_fault,output logic [7:0] pam_rdata,input logic pam_rsp_ready,
 output logic medium_request,medium_write,output logic [PAW-1:0] medium_address,output logic [3:0] medium_wstate,
 input logic medium_ready,medium_fault,input logic [31:0] pulse_width,pulse_reference);
 // Macro accepts request until ready; ready means operation completed durably.
 // Atomic nibble programming required. Reset/power failure cancels macro transaction.
 typedef enum logic [3:0] {IDLE,SCAN,CHECK,SELECT_SLOT,INVALIDATE,PROGRAM,VERIFY,COMMIT,RESPOND} st;
 st state;
 logic [31:0] addr,oldgen,newgen;logic [7:0] wd,olddata;logic wr,slot,target,good,oldslot,scanbad;
 logic [4:0] idx;logic [75:0] record_q,write_q; // marker at low nibble; generation, data, CRC
 logic [31:0] checkcrc,newcrc;logic [3:0] sym;logic sym_ok;logic [63:0] base;
 // CRC covers address, data and generation.
 function automatic [31:0] crc_record(input logic [31:0] a,g,input logic [7:0] d);
 logic [71:0] bits_q;logic [31:0] c;integer i;
 begin bits_q={g,d,a};c=32'hffffffff;for(i=0;i<72;i=i+1)c=(c>>1)^((c[0]^bits_q[i])?32'h82f63b78:32'h0);crc_record=~c;end endfunction
 assign checkcrc=crc_record(addr,record_q[35:4],record_q[43:36]);
 assign newcrc=crc_record(addr,newgen,wd);
 pam_pulse_decoder dec(pulse_width,pulse_reference,sym_ok,sym);
 assign base={32'b0,addr}*40;
 always_comb begin
 pam_ready=power_good&&reset_n&&state==IDLE;pam_rsp_valid=power_good&&reset_n&&state==RESPOND;
 medium_request=0;medium_write=0;medium_address=0;medium_wstate=0;
 if(power_good&&reset_n) case(state)
 SCAN:begin medium_request=1;medium_address=PAW'(base+20*slot+idx);end
 INVALIDATE,COMMIT:begin medium_request=1;medium_write=1;medium_address=PAW'(base+20*target);medium_wstate=state==COMMIT?4'ha:0;end
 PROGRAM:begin medium_request=1;medium_write=1;medium_address=PAW'(base+20*target+idx);medium_wstate=write_q[idx*4+:4];end
 VERIFY:begin medium_request=1;medium_address=PAW'(base+20*target+idx);end
 default: ; endcase end
 always_ff @(posedge clk or negedge reset_n) begin
 if(!reset_n) begin state<=IDLE;addr<=0;wd<=0;wr<=0;slot<=0;target<=0;good<=0;oldslot<=0;scanbad<=0;idx<=0;record_q<=0;write_q<=0;oldgen<=0;newgen<=0;olddata<=0;pam_fault<=0;pam_rdata<=0;end
 else if(!power_good) begin state<=IDLE;pam_fault<=0;pam_rdata<=0;end
 else case(state)
 IDLE:if(pam_valid) begin addr<=pam_addr;wd<=pam_wdata;wr<=pam_write;slot<=0;idx<=0;good<=0;scanbad<=0;record_q<=0;pam_fault<=0;pam_rdata<=0;oldgen<=0;
 if(pam_addr>=32'd1048576 || ({32'b0,pam_addr}+1)*40>(64'd1<<PAW)) begin pam_fault<=1;state<=RESPOND;end else state<=SCAN;end
 SCAN:if(medium_ready) begin if(medium_fault||!sym_ok) begin pam_fault<=1;state<=RESPOND;end else begin record_q[idx*4+:4]<=sym;if(idx==18)state<=CHECK;else idx<=idx+1'b1;end end
 CHECK:begin if(record_q[3:0]==4'ha && record_q[75:44]==checkcrc) begin if(!good||record_q[35:4]>oldgen) begin good<=1;oldgen<=record_q[35:4];olddata<=record_q[43:36];oldslot<=slot;end end
 else if(record_q[3:0]==4'ha)scanbad<=1;
 if(slot==0)begin slot<=1;idx<=0;record_q<=0;state<=SCAN;end else state<=SELECT_SLOT;end
 SELECT_SLOT:begin if(!wr)begin pam_fault<=!good; if(good)pam_rdata<=olddata;state<=RESPOND;end
 else if((!good&&scanbad)||(good&&oldgen==32'hffffffff))begin pam_fault<=1;state<=RESPOND;end
 else begin target<=good?!oldslot:0;newgen<=good?oldgen+1:1;state<=INVALIDATE;end end
 INVALIDATE:if(medium_ready)begin if(medium_fault)begin pam_fault<=1;state<=RESPOND;end else begin write_q<={newcrc,wd,newgen,4'h0};idx<=1;state<=PROGRAM;end end
 PROGRAM:if(medium_ready)begin if(medium_fault)begin pam_fault<=1;state<=RESPOND;end else if(idx==18)begin idx<=1;state<=VERIFY;end else idx<=idx+1'b1;end
 VERIFY:if(medium_ready)begin if(medium_fault||!sym_ok||sym!=write_q[idx*4+:4])begin pam_fault<=1;state<=RESPOND;end else if(idx==18)state<=COMMIT;else idx<=idx+1'b1;end
 COMMIT:if(medium_ready)begin pam_fault<=medium_fault;state<=RESPOND;end
 RESPOND:if(pam_rsp_ready)state<=IDLE;
 default:state<=IDLE;endcase end
endmodule


module pam_crc32c(input logic [39:0] payload, output logic [31:0] crc);
integer i; logic [31:0] c;
always_comb begin
 c=32'hffffffff;
 for(i=0;i<40;i=i+1) c=(c>>1)^((c[0]^payload[i])?32'h82f63b78:32'h0);
 crc=~c;
end
endmodule


// Width and reference in same TDC units. Reject beyond quarter-tick margin.
module pam_pulse_decoder(input logic [31:0] width_ticks,reference_ticks,
 output logic valid, output logic [3:0] symbol);
 logic [63:0] q,w,r,ideal,err;
 always_comb begin
 w={32'b0,width_ticks};r={32'b0,reference_ticks};q=0;ideal=0;err=0;valid=0;symbol=0;
 if(r!=0) begin q=(w+(r>>1))/r;ideal=q*r;err=(w>=ideal)?w-ideal:ideal-w;
 if(q>=1 && q<=16 && err*4<=r) begin valid=1;symbol=4'(q-1);end end
 end
endmodule


// Native GES80 ISA, hardwired decode. No Reduction ROM or payload RAM.
module ges80_microsequencer(input logic clk,reset_n,enable,irq,
 input logic [31:0] reset_vector,irq_vector,
 input logic [1:0] profile, input logic [31:0] gsu_tile_base, input logic [3:0] gsu_bpp,
 output logic irq_ack,halted,fault,retired,
 output logic [31:0] pc,acc,output logic [3:0] flags,
 output logic mem_valid,mem_write,output logic [31:0] mem_addr,
 output logic [7:0] mem_wdata,input logic mem_ready,mem_rsp_valid,mem_fault,
 input logic [7:0] mem_rdata,output logic mem_rsp_ready,
 output logic cmd_valid,output logic [3:0] cmd_op,
 output logic [31:0] a,b,c,input logic cmd_ready,result_valid,alu_fault,
 input logic [63:0] result,output logic result_ready,
 output logic plot_start,plot_read,output logic [31:0] tile_base,output logic [2:0] pixel_x,pixel_y,output logic [3:0] pixel_bpp,output logic [7:0] pixel_color,input logic plot_busy,plot_done,plot_fault,input logic [7:0] pixel_result);
 typedef enum logic [4:0] {STACK,STACKWAIT,BOOT,BOUNDARY,FETCH,FWAIT,ARG,AWAIT,DECODE,EXEC,EWAIT,DATA,DWAIT,RETIRE,HALT,ERR,PLOT,PWAIT,FRAME,FRAMEWAIT,VREAD,VWAIT,R303PTR,R303WAIT,R303WAI,R304READ,R304RWAIT,R304WRITE,R304WWAIT} st;
 st s; logic [7:0] r304byte; logic [15:0] r304banks; logic [1:0] r303phase; logic [15:0] r303base,r303pointer;
 function automatic [3:0] rc302_len(input logic [7:0] b);begin case(b)
8'h1B:rc302_len=4'd0;
8'h3B:rc302_len=4'd0;
8'h5B:rc302_len=4'd0;
8'h7B:rc302_len=4'd0;
8'h9B:rc302_len=4'd0;
8'hBB:rc302_len=4'd0;
8'hEB:rc302_len=4'd0;
8'h42:rc302_len=4'd1;
8'h5C:rc302_len=4'd3;
8'h64:rc302_len=4'd1;
8'h74:rc302_len=4'd1;
8'h9C:rc302_len=4'd2;
8'h9E:rc302_len=4'd2;
8'h07,8'h17,8'h13,8'h27,8'h37,8'h33,8'h47,8'h57,8'h53,8'h67,8'h77,8'h73,8'h87,8'h97,8'h93,8'hA7,8'hB7,8'hB3,8'hC7,8'hD7,8'hD3,8'hE7,8'hF7,8'hF3:rc302_len=4'd1;
8'hCB,8'hDB:rc302_len=4'd0;
8'h89:rc302_len=m8?4'd1:4'd2;
8'h04,8'h14,8'h34:rc302_len=4'd1;
8'h0c,8'h1c,8'h3c,8'h44,8'h54,8'h7c,8'hdc,8'hfc:rc302_len=4'd2;
default:rc302_len=4'd15;endcase end endfunction
 logic [15:0] qvalue,qread; logic qwide,qwrite; logic [15:0] qresult; logic qcarry; logic [3:0] qkind; logic [31:0] fr; logic [2:0] fi,fn; logic fp; logic [15:0] vec; logic vh; logic [7:0] vl; logic [7:0] dbr; logic [15:0] dp; wire [7:0] pbr=pc[23:16]; logic [15:0] sp; logic stack_push,stack_wide,stack_second; logic [15:0] stack_value; logic data_second; logic [7:0] data_lo; logic irq_mask,decimal_mode; logic [1:0] mode; logic [15:0] ix,iy; logic emu,m8,x8; logic [15:0] gx,gy; logic [7:0] gc; logic alt1; logic [7:0] raw; logic [7:0] opcode;logic [31:0] imm,epc,saved_acc;logic [3:0] saved_flags;
 logic [2:0] count,needed;logic in_irq,second;logic [31:0] temp;
 function automatic [7:0] translate(input logic [7:0] o,input logic [1:0] m);
 begin translate=8'hff;
 if(m==0)translate=(o<8'h80)?o:8'hff;
 else if(m==3 && o==8'hfb)translate=8'he4;
 else if(m==3 && o==8'h80)translate=8'he0;
 else if(m==3 && o==8'h82)translate=8'he1;
 else if(m==3 && o==8'hc2)translate=8'he2;
 else if(m==3 && o==8'he2)translate=8'he3;
 else if(m==3 && o==8'hda)translate=8'heb;
 else if(m==3 && o==8'hfa)translate=8'hec;
 else if(m==3 && o==8'h5a)translate=8'hed;
 else if(m==3 && o==8'h7a)translate=8'hee;
 else if(m==3 && o==8'hf4)translate=8'hef;
 else if(m==3 && o==8'h62)translate=8'hf0;
 else if(m==3 && o==8'h8b)translate=8'hf1;
 else if(m==3 && o==8'hab)translate=8'hf2;
 else if(m==3 && o==8'h0b)translate=8'hf3;
 else if(m==3 && o==8'h2b)translate=8'hf4;
 else if(m==3 && o==8'h4b)translate=8'hf5;
 else if(m==3 && o==8'h22)translate=8'hf6;
 else if(m==3 && o==8'h6b)translate=8'hf7;
 else if((m==1||m==3) && o==8'h00)translate=8'hf8;
 else if(m==3 && o==8'h02)translate=8'hf9;
 else if((m==1||m==3) && o==8'h40)translate=8'hfa;
 else if(m==3 && o==8'hd4)translate=8'hfc;
 else if((m==1||m==3)&&o==8'h05)translate=8'haf;
 else if((m==1||m==3)&&o==8'h15)translate=8'haf;
 else if((m==1||m==3)&&o==8'h0d)translate=8'haf;
 else if((m==1||m==3)&&o==8'h1d)translate=8'haf;
 else if((m==1||m==3)&&o==8'h19)translate=8'haf;
 else if((m==1||m==3)&&o==8'h25)translate=8'haf;
 else if((m==1||m==3)&&o==8'h35)translate=8'haf;
 else if((m==1||m==3)&&o==8'h2d)translate=8'haf;
 else if((m==1||m==3)&&o==8'h3d)translate=8'haf;
 else if((m==1||m==3)&&o==8'h39)translate=8'haf;
 else if((m==1||m==3)&&o==8'h45)translate=8'haf;
 else if((m==1||m==3)&&o==8'h55)translate=8'haf;
 else if((m==1||m==3)&&o==8'h4d)translate=8'haf;
 else if((m==1||m==3)&&o==8'h5d)translate=8'haf;
 else if((m==1||m==3)&&o==8'h59)translate=8'haf;
 else if((m==1||m==3)&&o==8'h65)translate=8'haf;
 else if((m==1||m==3)&&o==8'h75)translate=8'haf;
 else if((m==1||m==3)&&o==8'h6d)translate=8'haf;
 else if((m==1||m==3)&&o==8'h7d)translate=8'haf;
 else if((m==1||m==3)&&o==8'h79)translate=8'haf;
 else if((m==1||m==3)&&o==8'hc5)translate=8'haf;
 else if((m==1||m==3)&&o==8'hd5)translate=8'haf;
 else if((m==1||m==3)&&o==8'hcd)translate=8'haf;
 else if((m==1||m==3)&&o==8'hdd)translate=8'haf;
 else if((m==1||m==3)&&o==8'hd9)translate=8'haf;
 else if((m==1||m==3)&&o==8'he5)translate=8'haf;
 else if((m==1||m==3)&&o==8'hf5)translate=8'haf;
 else if((m==1||m==3)&&o==8'hed)translate=8'haf;
 else if((m==1||m==3)&&o==8'hfd)translate=8'haf;
 else if((m==1||m==3)&&o==8'hf9)translate=8'haf;
 else if((m==1||m==3) && o==8'h0a)translate=8'ha6;
 else if((m==1||m==3) && o==8'h4a)translate=8'ha7;
 else if((m==1||m==3) && o==8'h2a)translate=8'ha8;
 else if((m==1||m==3) && o==8'h6a)translate=8'ha9;
 else if(m==3 && o==8'h1a)translate=8'haa;
 else if(m==3 && o==8'h3a)translate=8'hab;
 else if((m==1||m==3) && o==8'h01)translate=8'hac;
 else if((m==1||m==3) && o==8'h11)translate=8'hac;
 else if(m==3 && o==8'h12)translate=8'hac;
 else if((m==1||m==3) && o==8'h21)translate=8'hac;
 else if((m==1||m==3) && o==8'h31)translate=8'hac;
 else if(m==3 && o==8'h32)translate=8'hac;
 else if((m==1||m==3) && o==8'h41)translate=8'hac;
 else if((m==1||m==3) && o==8'h51)translate=8'hac;
 else if(m==3 && o==8'h52)translate=8'hac;
 else if((m==1||m==3) && o==8'h61)translate=8'hac;
 else if((m==1||m==3) && o==8'h71)translate=8'hac;
 else if(m==3 && o==8'h72)translate=8'hac;
 else if((m==1||m==3) && o==8'h81)translate=8'hac;
 else if((m==1||m==3) && o==8'h91)translate=8'hac;
 else if(m==3 && o==8'h92)translate=8'hac;
 else if((m==1||m==3) && o==8'ha1)translate=8'hac;
 else if((m==1||m==3) && o==8'hb1)translate=8'hac;
 else if(m==3 && o==8'hb2)translate=8'hac;
 else if((m==1||m==3) && o==8'hc1)translate=8'hac;
 else if((m==1||m==3) && o==8'hd1)translate=8'hac;
 else if(m==3 && o==8'hd2)translate=8'hac;
 else if((m==1||m==3) && o==8'he1)translate=8'hac;
 else if((m==1||m==3) && o==8'hf1)translate=8'hac;
 else if(m==3 && o==8'hf2)translate=8'hac;
 else if((m==1||m==3)&&o==8'h06)translate=8'had;
 else if((m==1||m==3)&&o==8'h0e)translate=8'had;
 else if((m==1||m==3)&&o==8'h16)translate=8'had;
 else if((m==1||m==3)&&o==8'h1e)translate=8'had;
 else if((m==1||m==3)&&o==8'h26)translate=8'had;
 else if((m==1||m==3)&&o==8'h2e)translate=8'had;
 else if((m==1||m==3)&&o==8'h36)translate=8'had;
 else if((m==1||m==3)&&o==8'h3e)translate=8'had;
 else if((m==1||m==3)&&o==8'h46)translate=8'had;
 else if((m==1||m==3)&&o==8'h4e)translate=8'had;
 else if((m==1||m==3)&&o==8'h56)translate=8'had;
 else if((m==1||m==3)&&o==8'h5e)translate=8'had;
 else if((m==1||m==3)&&o==8'h66)translate=8'had;
 else if((m==1||m==3)&&o==8'h6e)translate=8'had;
 else if((m==1||m==3)&&o==8'h76)translate=8'had;
 else if((m==1||m==3)&&o==8'h7e)translate=8'had;
 else if((m==1||m==3)&&o==8'hc6)translate=8'had;
 else if((m==1||m==3)&&o==8'hce)translate=8'had;
 else if((m==1||m==3)&&o==8'hd6)translate=8'had;
 else if((m==1||m==3)&&o==8'hde)translate=8'had;
 else if((m==1||m==3)&&o==8'he6)translate=8'had;
 else if((m==1||m==3)&&o==8'hee)translate=8'had;
 else if((m==1||m==3)&&o==8'hf6)translate=8'had;
 else if((m==1||m==3)&&o==8'hfe)translate=8'had;
 else if((m==1||m==3)&&o==8'ha6)translate=8'had;
 else if((m==1||m==3)&&o==8'hae)translate=8'had;
 else if((m==1||m==3)&&o==8'hb6)translate=8'had;
 else if((m==1||m==3)&&o==8'hbe)translate=8'had;
 else if((m==1||m==3)&&o==8'ha4)translate=8'had;
 else if((m==1||m==3)&&o==8'hac)translate=8'had;
 else if((m==1||m==3)&&o==8'hb4)translate=8'had;
 else if((m==1||m==3)&&o==8'hbc)translate=8'had;
 else if((m==1||m==3)&&o==8'h86)translate=8'had;
 else if((m==1||m==3)&&o==8'h8e)translate=8'had;
 else if((m==1||m==3)&&o==8'h96)translate=8'had;
 else if((m==1||m==3)&&o==8'h84)translate=8'had;
 else if((m==1||m==3)&&o==8'h8c)translate=8'had;
 else if((m==1||m==3)&&o==8'h94)translate=8'had;
 else if((m==1||m==3)&&o==8'he4)translate=8'had;
 else if((m==1||m==3)&&o==8'hec)translate=8'had;
 else if((m==1||m==3)&&o==8'hc4)translate=8'had;
 else if((m==1||m==3)&&o==8'hcc)translate=8'had;
 else if((m==1||m==3)&&o==8'h24)translate=8'had;
 else if((m==1||m==3)&&o==8'h2c)translate=8'had;
 else if((m==1||m==3)&&o==8'h6c)translate=8'had;
 else if(m==3 && o==8'h0f)translate=8'hac;
 else if(m==3 && o==8'h1f)translate=8'hac;
 else if(m==3 && o==8'h03)translate=8'hac;
 else if(m==3 && o==8'h2f)translate=8'hac;
 else if(m==3 && o==8'h3f)translate=8'hac;
 else if(m==3 && o==8'h23)translate=8'hac;
 else if(m==3 && o==8'h4f)translate=8'hac;
 else if(m==3 && o==8'h5f)translate=8'hac;
 else if(m==3 && o==8'h43)translate=8'hac;
 else if(m==3 && o==8'h6f)translate=8'hac;
 else if(m==3 && o==8'h7f)translate=8'hac;
 else if(m==3 && o==8'h63)translate=8'hac;
 else if(m==3 && o==8'h8f)translate=8'hac;
 else if(m==3 && o==8'h9f)translate=8'hac;
 else if(m==3 && o==8'h83)translate=8'hac;
 else if(m==3 && o==8'haf)translate=8'hac;
 else if(m==3 && o==8'hbf)translate=8'hac;
 else if(m==3 && o==8'ha3)translate=8'hac;
 else if(m==3 && o==8'hcf)translate=8'hac;
 else if(m==3 && o==8'hdf)translate=8'hac;
 else if(m==3 && o==8'hc3)translate=8'hac;
 else if(m==3 && o==8'hef)translate=8'hac;
 else if(m==3 && o==8'hff)translate=8'hac;
 else if(m==3 && o==8'he3)translate=8'hac;
 else if(m==1||m==3)case(o)
 8'hea:translate=8'h01;8'ha9:translate=8'h80;8'h29:translate=8'h81;8'h09:translate=8'h82;8'h49:translate=8'h83;
 8'had:translate=8'h84;8'h8d:translate=8'h85;8'h4c:translate=8'h86;8'hf0:translate=8'h87;8'hd0:translate=8'h88;
 8'h18:translate=8'h89;8'h38:translate=8'h8a;8'h69:translate=8'h8b;8'he9:translate=8'h8c;8'ha2:translate=8'ha0;8'ha0:translate=8'ha1;8'haa:translate=8'ha2;8'ha8:translate=8'ha3;8'h8a:translate=8'ha4;8'h98:translate=8'ha5;8'hc9:translate=8'hae;8'h78:translate=8'hb0;8'h58:translate=8'hb1;8'hd8:translate=8'hb2;8'hf8:translate=8'hb3;8'h9a:translate=8'hb4;8'hba:translate=8'hb5;8'he8:translate=8'hb6;8'hca:translate=8'hb7;8'hc8:translate=8'hb8;8'h88:translate=8'hb9;8'hb8:translate=8'hba;8'h10:translate=8'hc0;8'h30:translate=8'hc1;8'h50:translate=8'hc2;8'h70:translate=8'hc3;8'h90:translate=8'hc4;8'hb0:translate=8'hc5;8'ha5:translate=8'hd0;8'hb5:translate=8'hd1;8'hbd:translate=8'hd2;8'hb9:translate=8'hd3;8'h85:translate=8'hd4;8'h95:translate=8'hd5;8'h9d:translate=8'hd6;8'h99:translate=8'hd7;8'he0:translate=8'hd8;8'hc0:translate=8'hd9;8'h48:translate=8'he5;8'h68:translate=8'he6;8'h08:translate=8'he7;8'h28:translate=8'he8;8'h20:translate=8'he9;8'h60:translate=8'hea;default:;
 endcase
 else if(m==2)case(o)
 8'h00:translate=8'h00;8'h01:translate=8'h01;8'hf0:translate=8'h90;8'hf1:translate=8'h91;8'hf2:translate=8'h92;
 8'h3d:translate=8'h93;8'h4c:translate=8'h94;8'h4e:translate=8'h95;8'h51:translate=8'h96;8'h61:translate=8'h97;default:;
 endcase end endfunction
 function automatic [2:0] length(input logic [7:0] o);
 case(o) 8'hf6:length=3;8'hf8,8'hf9,8'hfc:length=1;8'he9,8'hef,8'hf0:length=2;8'he0,8'he2,8'he3:length=1;8'he1:length=2;8'hd8,8'hd9:length=1;8'hd0,8'hd1,8'hd4,8'hd5:length=1;8'hd2,8'hd3,8'hd6,8'hd7:length=2;8'hc0,8'hc1,8'hc2,8'hc3,8'hc4,8'hc5:length=1;8'ha0,8'ha1,8'hae:length=1;8'h80,8'h81,8'h82,8'h83,8'h87,8'h88,8'h8b,8'h8c:length=1;8'h84,8'h85,8'h86,8'h90,8'h91,8'h92:length=2; 8'h10: length=1; 8'h11:length=2;
 8'h12,8'h20,8'h21,8'h22,8'h23,8'h24,8'h25,8'h26,8'h27,8'h30,8'h31,8'h40,8'h41,8'h42,8'h60,8'h61:length=4;
 default:length=0;endcase endfunction
 function automatic [7:0] mem_math_op(input logic [7:0] o);
 case(o[7:5]) 3'd0:mem_math_op=8'h82;3'd1:mem_math_op=8'h81;3'd2:mem_math_op=8'h83;3'd3:mem_math_op=8'h8b;3'd6:mem_math_op=8'hae;3'd7:mem_math_op=8'h8c;default:mem_math_op=8'hff;endcase endfunction
 function automatic [2:0] operand_length(input logic [7:0] o);
 begin operand_length=length(o);if(o==8'had)operand_length=(mem_rdata==8'h0e||mem_rdata==8'h1e||mem_rdata==8'h2e||mem_rdata==8'h3e||mem_rdata==8'h4e||mem_rdata==8'h5e||mem_rdata==8'h6e||mem_rdata==8'h7e||mem_rdata==8'hce||mem_rdata==8'hde||mem_rdata==8'hee||mem_rdata==8'hfe||mem_rdata==8'hae||mem_rdata==8'hbe||mem_rdata==8'hac||mem_rdata==8'hbc||mem_rdata==8'h8e||mem_rdata==8'h8c||mem_rdata==8'hec||mem_rdata==8'hcc||mem_rdata==8'h2c||mem_rdata==8'h6c)?2:1;if(o==8'hac)operand_length=(mem_rdata[4:0]==5'h0f||mem_rdata[4:0]==5'h1f)?3:1; if(o==8'haf)operand_length=(mem_rdata[4:0]==5||mem_rdata[4:0]==21)?1:2; if(mode==3)begin if((o==8'h80||o==8'h81||o==8'h82||o==8'h83||o==8'h8b||o==8'h8c||o==8'hae) && !m8)operand_length=2; if((o==8'ha0||o==8'ha1||o==8'hd8||o==8'hd9)&&!x8)operand_length=2;end end endfunction
 always_comb begin
 mem_valid=(s==FETCH||s==ARG||s==DATA||s==STACK||s==FRAME||s==VREAD||s==R303PTR||s==R304READ||s==R304WRITE);mem_write=(s==DATA&&(opcode==8'h31||opcode==8'h85));
 mem_addr=s==DATA?((mode==3&&(raw==8'had||raw==8'h8d))?{8'b0,dbr,imm[15:0]}:imm):pc;mem_wdata=acc[7:0];mem_rsp_ready=(s==FWAIT||s==AWAIT||s==DWAIT||s==STACKWAIT||s==FRAMEWAIT||s==VWAIT||s==R303WAIT||s==R304RWAIT||s==R304WWAIT);
 if(s==DATA && data_second)begin mem_addr=(mode==3&&((opcode==8'haf&&raw[4:0]!=5'h05&&raw[4:0]!=5'h15)||(raw[4:0]==5'h01||raw[4:0]==5'h11||raw[4:0]==5'h12)||raw==8'hbd||raw==8'hb9||raw==8'h9d||raw==8'h99))?{8'b0,24'(imm+1)}:{mem_addr[31:16],16'(imm+1)};mem_wdata=acc[15:8];end
 if(s==STACK)begin mem_write=stack_push;mem_addr={16'b0,sp};mem_wdata=(stack_wide&&!stack_second)?stack_value[15:8]:stack_value[7:0];end
 if(s==R303PTR)begin mem_addr={8'b0,((raw==8'h7c||raw==8'hfc)?pbr:8'b0),16'(r303base+r303phase)};mem_write=0;end
 if(s==R304READ)begin mem_addr={8'b0,r304banks[15:8],ix};mem_write=0;end
 if(s==R304WRITE)begin mem_addr={8'b0,r304banks[7:0],iy};mem_write=1;mem_wdata=r304byte;end if(s==FRAME)begin mem_addr={16'b0,sp};mem_write=fp;mem_wdata=fr[fi*8+:8];end if(s==VREAD)begin mem_addr=(opcode==8'hac&&(mode==1||(emu&&dp[7:0]==0)))?{16'b0,vec[15:8],8'(vec+vh)}:{16'b0,16'(vec+vh)};if(opcode==8'had&&raw==8'h6c)mem_addr=(mode==1)?{16'b0,vec[15:8],8'(vec+vh)}:{16'b0,16'(vec+vh)};mem_write=0;end
 if(s==DATA&&opcode==8'had)begin mem_write=qwrite;mem_wdata=data_second?qvalue[15:8]:qvalue[7:0];end
 qread=qwide?{mem_rdata,data_lo}:{8'b0,mem_rdata};qresult=qread;qcarry=flags[2];
 case(qkind)
 13:qresult=qread|acc[15:0];14:qresult=qread&~acc[15:0];
 0:begin qresult=qread<<1;qcarry=qwide?qread[15]:qread[7];end
 1:begin qresult=(qread<<1)|flags[2];qcarry=qwide?qread[15]:qread[7];end
 2:begin qresult=qread>>1;qcarry=qread[0];end
 3:begin qresult=(qread>>1)|(qwide?{flags[2],15'b0}:{8'b0,flags[2],7'b0});qcarry=qread[0];end
 4:qresult=qread-1'b1;5:qresult=qread+1'b1;
 10:begin qresult=ix-qread;qcarry=ix>=qread;end 11:begin qresult=iy-qread;qcarry=iy>=qread;end
 default:begin end endcase
 if(!qwide)qresult[15:8]=0;
 cmd_valid=s==EXEC;result_ready=s==EWAIT;a=acc;b=imm;c=0;cmd_op=0;
 case(opcode) 8'h21:cmd_op=1;8'h22:cmd_op=2;8'h23:cmd_op=3;8'h24:cmd_op=4;8'h25:cmd_op=5;8'h26:cmd_op=6;
 8'h27:begin if(second)begin a=temp;b=acc;cmd_op=0;end else cmd_op=2;end
 8'hd8:begin a=(mode==3&&!x8)?{16'b0,ix}:{24'b0,ix[7:0]};cmd_op=1;end 8'hd9:begin a=(mode==3&&!x8)?{16'b0,iy}:{24'b0,iy[7:0]};cmd_op=1;end 8'hae:cmd_op=1;8'h81:cmd_op=4;8'h82:cmd_op=5;8'h83:cmd_op=6;
 8'h8b:begin cmd_op=0;b=imm+{31'b0,flags[2]};end
 8'h8c:begin cmd_op=1;b=imm+{31'b0,!flags[2]};end
 8'h96:begin cmd_op=0;b={16'b0,gx};end
 8'h97:begin cmd_op=1;b={16'b0,gx};end
 default:cmd_op=0;endcase
 if((mode==1||mode==3)&&(opcode==8'h81||opcode==8'h82||opcode==8'h83||opcode==8'h8b||opcode==8'h8c||opcode==8'hae))a=(mode==3&&!m8)?{16'b0,acc[15:0]}:{24'b0,acc[7:0]};
 plot_start=reset_n&&s==PLOT&&!plot_busy;plot_read=opcode==8'h61;tile_base=imm;pixel_x=acc[2:0];pixel_y=acc[5:3];pixel_bpp=acc[9:6];pixel_color=acc[17:10];
 if(mode==2)begin plot_read=alt1;tile_base=gsu_tile_base;pixel_x=gx[2:0];pixel_y=gy[2:0];pixel_bpp=gsu_bpp;pixel_color=gc;end
 halted=s==HALT;fault=s==ERR;retired=s==RETIRE;
 if(!reset_n)begin mem_valid=0;mem_rsp_ready=0;cmd_valid=0;result_ready=0;end
 end
 always_ff @(posedge clk or negedge reset_n)begin
 if(!reset_n)begin qvalue<=0;qwide<=0;qwrite<=0;qkind<=0;fr<=0;fi<=0;fn<=0;fp<=0;vec<=0;vh<=0;vl<=0;dbr<=0;dp<=0;emu<=1;m8<=1;x8<=1;s<=BOOT;mode<=0;ix<=0;iy<=0;gx<=0;gy<=0;gc<=0;alt1<=0;raw<=0;pc<=0;acc<=0;flags<=0;opcode<=0;imm<=0;epc<=0;saved_acc<=0;saved_flags<=0;count<=0;needed<=0;in_irq<=0;second<=0;temp<=0;irq_ack<=0;end
 else begin irq_ack<=0;case(s)
 BOOT:begin sp<=16'h01fd;data_second<=0;stack_second<=0;irq_mask<=1;decimal_mode<=0;pc<=(profile==1||profile==3)?{16'b0,reset_vector[15:0]}:reset_vector;mode<=profile;s<=BOUNDARY;end
 BOUNDARY:if(enable)begin if(irq&&(mode==1||mode==3)&&!irq_mask)begin opcode<=8'hfb;fp<=1;fi<=(mode==3&&!emu)?3:2;fn<=(mode==3&&!emu)?4:3;fr<={pbr,pc[15:0],{flags[1],flags[3],m8,x8,decimal_mode,irq_mask,flags[0],flags[2]}};s<=FRAME; if(mode==1||emu)fr[5:4]<=2'b10;vec<=(mode==3&&!emu)?16'hffee:16'hfffe;irq_ack<=1;end else if(irq&&mode==2)s<=ERR;else if(irq&&!in_irq&&mode==0)begin epc<=pc;saved_acc<=acc;saved_flags<=flags;in_irq<=1;pc<=irq_vector;irq_ack<=1;end else s<=FETCH;end
 FETCH:if(mem_ready)s<=FWAIT;
 FWAIT:if(mem_rsp_valid)begin if(mem_fault)s<=ERR;else begin raw<=mem_rdata;opcode<=translate(mem_rdata,mode);pc<=(mode==1||mode==3)?{pc[31:16],16'(pc+1)}:pc+1;imm<=0;count<=0;needed<=((mode==3&&rc302_len(mem_rdata)!=15)?rc302_len(mem_rdata):operand_length(translate(mem_rdata,mode)));second<=0;s<=((mode==3&&rc302_len(mem_rdata)!=15)?rc302_len(mem_rdata):operand_length(translate(mem_rdata,mode)))==0?DECODE:ARG;end end
 ARG:if(mem_ready)s<=AWAIT;
 AWAIT:if(mem_rsp_valid)begin if(mem_fault)s<=ERR;else begin imm[count*8+:8]<=mem_rdata;pc<=(mode==1||mode==3)?{pc[31:16],16'(pc+1)}:pc+1;count<=count+1'b1;s<=count+1==needed?DECODE:ARG;end end
 DECODE:if(mode==3&&rc302_len(raw)!=15)begin case(raw)
8'h04:begin imm<={16'b0,16'(dp+imm[7:0])};opcode<=8'had;qkind<=4'd13;qwide<=!m8;qwrite<=0;data_second<=0;s<=DATA;end
8'h0C:begin imm<={8'b0,dbr,imm[15:0]};opcode<=8'had;qkind<=4'd13;qwide<=!m8;qwrite<=0;data_second<=0;s<=DATA;end
8'h14:begin imm<={16'b0,16'(dp+imm[7:0])};opcode<=8'had;qkind<=4'd14;qwide<=!m8;qwrite<=0;data_second<=0;s<=DATA;end
8'h1C:begin imm<={8'b0,dbr,imm[15:0]};opcode<=8'had;qkind<=4'd14;qwide<=!m8;qwrite<=0;data_second<=0;s<=DATA;end
8'h34:begin imm<=(emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+ix)}:{16'b0,16'(dp+imm[7:0]+ix)};opcode<=8'had;qkind<=4'd12;qwide<=!m8;qwrite<=0;data_second<=0;s<=DATA;end
8'h3C:begin imm<={8'b0,24'({dbr,imm[15:0]}+ix)};opcode<=8'had;qkind<=4'd12;qwide<=!m8;qwrite<=0;data_second<=0;s<=DATA;end
8'h44,8'h54:begin r304banks<=imm[15:0];s<=R304READ;end
8'h7c,8'hfc,8'hdc:begin r303base<=raw==8'hdc?imm[15:0]:16'(imm+ix);r303phase<=0;s<=R303PTR;end

8'h07,8'h17,8'h13,8'h27,8'h37,8'h33,8'h47,8'h57,8'h53,8'h67,8'h77,8'h73,8'h87,8'h97,8'h93,8'hA7,8'hB7,8'hB3,8'hC7,8'hD7,8'hD3,8'hE7,8'hF7,8'hF3:begin r303base<=(raw[4:0]==5'h13)?sp+imm[7:0]:dp+imm[7:0];r303phase<=0;s<=R303PTR;end
8'hCB:s<=R303WAI;
8'hDB:s<=HALT;
8'h89:begin flags[0]<=m8?((acc[7:0]&imm[7:0])==0):((acc[15:0]&imm[15:0])==0);s<=RETIRE;end

8'h1B:begin s<=RETIRE;sp<=emu?{8'h01,acc[7:0]}:acc[15:0]; end
8'h3B:begin s<=RETIRE;acc[15:0]<=sp;flags[1:0]<={sp[15],sp==0}; end
8'h5B:begin s<=RETIRE;dp<=acc[15:0];flags[1:0]<={acc[15],acc[15:0]==0}; end
8'h7B:begin s<=RETIRE;acc[15:0]<=dp;flags[1:0]<={dp[15],dp==0}; end
8'h9B:begin s<=RETIRE;iy<=x8?{8'b0,ix[7:0]}:ix;flags[1:0]<=x8?{ix[7],ix[7:0]==0}:{ix[15],ix==0}; end
8'hBB:begin s<=RETIRE;ix<=x8?{8'b0,iy[7:0]}:iy;flags[1:0]<=x8?{iy[7],iy[7:0]==0}:{iy[15],iy==0}; end
8'hEB:begin s<=RETIRE;acc[15:0]<={acc[7:0],acc[15:8]};flags[1:0]<={acc[15],acc[15:8]==0}; end
8'h42:begin s<=RETIRE; end
8'h5C:begin s<=RETIRE;pc<={8'b0,imm[23:0]}; end
8'h64:begin imm<={16'b0,16'(dp+imm[7:0])};opcode<=8'had;qkind<=4'd8;qwide<=!m8;qwrite<=1;qvalue<=0;data_second<=0;s<=DATA; end
8'h74:begin imm<=(emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+ix)}:{16'b0,16'(dp+imm[7:0]+ix)};opcode<=8'had;qkind<=4'd8;qwide<=!m8;qwrite<=1;qvalue<=0;data_second<=0;s<=DATA; end
8'h9C:begin imm<={8'b0,dbr,imm[15:0]};opcode<=8'had;qkind<=4'd8;qwide<=!m8;qwrite<=1;qvalue<=0;data_second<=0;s<=DATA; end
8'h9E:begin imm<={8'b0,24'({dbr,imm[15:0]}+ix)};opcode<=8'had;qkind<=4'd8;qwide<=!m8;qwrite<=1;qvalue<=0;data_second<=0;s<=DATA; end
default:s<=ERR;endcase end else if(mode==3&&!emu && !(opcode==8'he2||opcode==8'he3||opcode==8'he4||(opcode>=8'ha6&&opcode<=8'hab)||(opcode>=8'hd0&&opcode<=8'hd7)||opcode==8'had||opcode==8'hac||opcode==8'haf||opcode==8'h81||opcode==8'h82||opcode==8'h83||opcode==8'h8b||opcode==8'h8c||opcode==8'hae||opcode==8'hd8||opcode==8'hd9||opcode==8'h80||opcode==8'ha0||opcode==8'ha1||opcode==8'h89||opcode==8'h8a||opcode==8'h01||opcode==8'he0||opcode==8'he1||opcode==8'he5||opcode==8'he6||opcode==8'h84||opcode==8'h85||opcode==8'hb4||opcode==8'hb5|| (opcode>=8'he7 && opcode<=8'hfc)))s<=ERR;else if(mode==2&&alt1&&opcode!=8'h94&&opcode!=8'h93)s<=ERR;else case(opcode)
 8'had:begin data_second<=0;case(raw)
8'h06:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};qkind<=4'd0;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h0e:begin imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};qkind<=4'd0;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h16:begin imm<=(mode==3)?((emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+ix)}:{16'b0,16'(dp+imm[7:0]+ix)}):{24'b0,8'(imm+ix)};qkind<=4'd0;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h1e:begin imm<={8'b0,((mode==3)?dbr:8'b0),16'(imm+ix)};qkind<=4'd0;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h26:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};qkind<=4'd1;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h2e:begin imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};qkind<=4'd1;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h36:begin imm<=(mode==3)?((emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+ix)}:{16'b0,16'(dp+imm[7:0]+ix)}):{24'b0,8'(imm+ix)};qkind<=4'd1;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h3e:begin imm<={8'b0,((mode==3)?dbr:8'b0),16'(imm+ix)};qkind<=4'd1;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h46:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};qkind<=4'd2;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h4e:begin imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};qkind<=4'd2;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h56:begin imm<=(mode==3)?((emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+ix)}:{16'b0,16'(dp+imm[7:0]+ix)}):{24'b0,8'(imm+ix)};qkind<=4'd2;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h5e:begin imm<={8'b0,((mode==3)?dbr:8'b0),16'(imm+ix)};qkind<=4'd2;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h66:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};qkind<=4'd3;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h6e:begin imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};qkind<=4'd3;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h76:begin imm<=(mode==3)?((emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+ix)}:{16'b0,16'(dp+imm[7:0]+ix)}):{24'b0,8'(imm+ix)};qkind<=4'd3;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h7e:begin imm<={8'b0,((mode==3)?dbr:8'b0),16'(imm+ix)};qkind<=4'd3;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hc6:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};qkind<=4'd4;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hce:begin imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};qkind<=4'd4;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hd6:begin imm<=(mode==3)?((emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+ix)}:{16'b0,16'(dp+imm[7:0]+ix)}):{24'b0,8'(imm+ix)};qkind<=4'd4;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hde:begin imm<={8'b0,((mode==3)?dbr:8'b0),16'(imm+ix)};qkind<=4'd4;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'he6:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};qkind<=4'd5;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hee:begin imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};qkind<=4'd5;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hf6:begin imm<=(mode==3)?((emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+ix)}:{16'b0,16'(dp+imm[7:0]+ix)}):{24'b0,8'(imm+ix)};qkind<=4'd5;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hfe:begin imm<={8'b0,((mode==3)?dbr:8'b0),16'(imm+ix)};qkind<=4'd5;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'ha6:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};qkind<=4'd6;qwide<=(mode==3&&!x8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hae:begin imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};qkind<=4'd6;qwide<=(mode==3&&!x8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hb6:begin imm<=(mode==3)?((emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+iy)}:{16'b0,16'(dp+imm[7:0]+iy)}):{24'b0,8'(imm+iy)};qkind<=4'd6;qwide<=(mode==3&&!x8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hbe:begin imm<={8'b0,((mode==3)?dbr:8'b0),16'(imm+iy)};qkind<=4'd6;qwide<=(mode==3&&!x8);qwrite<=0;qvalue<=0;s<=DATA; end
8'ha4:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};qkind<=4'd7;qwide<=(mode==3&&!x8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hac:begin imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};qkind<=4'd7;qwide<=(mode==3&&!x8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hb4:begin imm<=(mode==3)?((emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+ix)}:{16'b0,16'(dp+imm[7:0]+ix)}):{24'b0,8'(imm+ix)};qkind<=4'd7;qwide<=(mode==3&&!x8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hbc:begin imm<={8'b0,((mode==3)?dbr:8'b0),16'(imm+ix)};qkind<=4'd7;qwide<=(mode==3&&!x8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h86:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};qkind<=4'd8;qwide<=(mode==3&&!x8);qwrite<=1;qvalue<=ix;s<=DATA; end
8'h8e:begin imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};qkind<=4'd8;qwide<=(mode==3&&!x8);qwrite<=1;qvalue<=ix;s<=DATA; end
8'h96:begin imm<=(mode==3)?((emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+iy)}:{16'b0,16'(dp+imm[7:0]+iy)}):{24'b0,8'(imm+iy)};qkind<=4'd8;qwide<=(mode==3&&!x8);qwrite<=1;qvalue<=ix;s<=DATA; end
8'h84:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};qkind<=4'd9;qwide<=(mode==3&&!x8);qwrite<=1;qvalue<=iy;s<=DATA; end
8'h8c:begin imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};qkind<=4'd9;qwide<=(mode==3&&!x8);qwrite<=1;qvalue<=iy;s<=DATA; end
8'h94:begin imm<=(mode==3)?((emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+ix)}:{16'b0,16'(dp+imm[7:0]+ix)}):{24'b0,8'(imm+ix)};qkind<=4'd9;qwide<=(mode==3&&!x8);qwrite<=1;qvalue<=iy;s<=DATA; end
8'he4:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};qkind<=4'd10;qwide<=(mode==3&&!x8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hec:begin imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};qkind<=4'd10;qwide<=(mode==3&&!x8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hc4:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};qkind<=4'd11;qwide<=(mode==3&&!x8);qwrite<=0;qvalue<=0;s<=DATA; end
8'hcc:begin imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};qkind<=4'd11;qwide<=(mode==3&&!x8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h24:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};qkind<=4'd12;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h2c:begin imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};qkind<=4'd12;qwide<=(mode==3&&!m8);qwrite<=0;qvalue<=0;s<=DATA; end
8'h6c:begin vec<=imm[15:0];vh<=0;s<=VREAD; end
 default:s<=ERR;endcase end
 8'ha6:begin if(mode==3&&!m8)begin acc[15:0]<=16'((acc[15:0]<<1));flags[0]<=(16'((acc[15:0]<<1))==0);flags[1]<=(16'((acc[15:0]<<1))>>15);flags[2]<=acc[15];end else begin acc[7:0]<=8'((acc[7:0]<<1));flags[0]<=(8'((acc[7:0]<<1))==0);flags[1]<=(8'((acc[7:0]<<1))>>7);flags[2]<=acc[7];end s<=RETIRE;end
 8'ha7:begin if(mode==3&&!m8)begin acc[15:0]<=16'((acc[15:0]>>1));flags[0]<=(16'((acc[15:0]>>1))==0);flags[1]<=(16'((acc[15:0]>>1))>>15);flags[2]<=acc[0];end else begin acc[7:0]<=8'((acc[7:0]>>1));flags[0]<=(8'((acc[7:0]>>1))==0);flags[1]<=(8'((acc[7:0]>>1))>>7);flags[2]<=acc[0];end s<=RETIRE;end
 8'ha8:begin if(mode==3&&!m8)begin acc[15:0]<=16'(((acc[15:0]<<1)|flags[2]));flags[0]<=(16'(((acc[15:0]<<1)|flags[2]))==0);flags[1]<=(16'(((acc[15:0]<<1)|flags[2]))>>15);flags[2]<=acc[15];end else begin acc[7:0]<=8'(((acc[7:0]<<1)|flags[2]));flags[0]<=(8'(((acc[7:0]<<1)|flags[2]))==0);flags[1]<=(8'(((acc[7:0]<<1)|flags[2]))>>7);flags[2]<=acc[7];end s<=RETIRE;end
 8'ha9:begin if(mode==3&&!m8)begin acc[15:0]<=16'(((acc[15:0]>>1)|(16'(flags[2])<<15)));flags[0]<=(16'(((acc[15:0]>>1)|(16'(flags[2])<<15)))==0);flags[1]<=(16'(((acc[15:0]>>1)|(16'(flags[2])<<15)))>>15);flags[2]<=acc[0];end else begin acc[7:0]<=8'(((acc[7:0]>>1)|(8'(flags[2])<<7)));flags[0]<=(8'(((acc[7:0]>>1)|(8'(flags[2])<<7)))==0);flags[1]<=(8'(((acc[7:0]>>1)|(8'(flags[2])<<7)))>>7);flags[2]<=acc[0];end s<=RETIRE;end
 8'haa:begin if(mode==3&&!m8)begin acc[15:0]<=16'((acc[15:0]+16'd1));flags[0]<=(16'((acc[15:0]+16'd1))==0);flags[1]<=(16'((acc[15:0]+16'd1))>>15);end else begin acc[7:0]<=8'((acc[7:0]+8'd1));flags[0]<=(8'((acc[7:0]+8'd1))==0);flags[1]<=(8'((acc[7:0]+8'd1))>>7);end s<=RETIRE;end
 8'hab:begin if(mode==3&&!m8)begin acc[15:0]<=16'((acc[15:0]-16'd1));flags[0]<=(16'((acc[15:0]-16'd1))==0);flags[1]<=(16'((acc[15:0]-16'd1))>>15);end else begin acc[7:0]<=8'((acc[7:0]-8'd1));flags[0]<=(8'((acc[7:0]-8'd1))==0);flags[1]<=(8'((acc[7:0]-8'd1))>>7);end s<=RETIRE;end
 8'hac:begin vh<=0;data_second<=0;if(raw[4:0]==5'h0f||raw[4:0]==5'h1f||raw[4:0]==5'h03)begin imm<=raw[4:0]==5'h03?{16'b0,16'(sp+imm[7:0])}:{8'b0,24'(imm+(raw[4:0]==5'h1f?ix:0))};case(raw[7:5]) 3'd4:opcode<=8'h85;3'd5:opcode<=8'h84;default:opcode<=8'haf;endcase s<=DATA;end else begin if(mode==1)vec<={8'b0,8'(imm[7:0]+(raw[4:0]==1?ix:0))};else if(emu&&dp[7:0]==0)vec<={dp[15:8],8'(imm[7:0]+(raw[4:0]==1?ix:0))};else vec<=dp+imm[7:0]+(raw[4:0]==1?ix:0);s<=VREAD;end end
 8'haf:begin data_second<=0;case(raw[4:0])
 5'h05:imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};
 5'h15:imm<=(mode==3)?((emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+ix)}:{16'b0,16'(dp+imm[7:0]+ix)}):{24'b0,8'(imm+ix)};
 5'h0d:imm<={8'b0,((mode==3)?dbr:8'b0),imm[15:0]};
 5'h1d:imm<=(mode==3)?{8'b0,24'({dbr,imm[15:0]}+ix)}:{16'b0,16'(imm+ix)};
 default:imm<=(mode==3)?{8'b0,24'({dbr,imm[15:0]}+iy)}:{16'b0,16'(imm+iy)};endcase s<=DATA;end
 8'hfc:begin vec<=dp+{8'b0,imm[7:0]};vh<=0;s<=VREAD;end
 8'hf6:begin fp<=1;fi<=2;fn<=3;fr<={8'b0,pbr,16'(pc-1)};s<=FRAME;end
 8'hf7,8'hfa:begin fp<=0;fi<=0;fn<=opcode==8'hfa&&mode==3&&!emu?4:3;sp<=(mode==3&&!emu)?sp+16'd1:{8'h01,8'(sp+1)};s<=FRAME;end
 8'hf8,8'hf9:begin fp<=1;fi<=(mode==3&&!emu)?3:2;fn<=(mode==3&&!emu)?4:3;fr<={pbr,pc[15:0],{flags[1],flags[3],m8,x8,decimal_mode,irq_mask,flags[0],flags[2]}};s<=FRAME; if(mode==1||emu)fr[5:4]<=2'b11;vec<=opcode==8'hf9?(!emu?16'hffe4:16'hfff4):((mode==3&&!emu)?16'hffe6:16'hfffe);end
 8'hf1,8'hf2,8'hf3,8'hf4,8'hf5:begin stack_second<=0;stack_push<=opcode==8'hf1||opcode==8'hf3||opcode==8'hf5;stack_wide<=opcode==8'hf3||opcode==8'hf4;case(opcode) 8'hf1:stack_value<={8'b0,dbr};8'hf3:stack_value<=dp;8'hf5:stack_value<={8'b0,pbr};default:stack_value<=0;endcase if(opcode==8'hf2||opcode==8'hf4)sp<=!emu?sp+16'd1:{8'h01,8'(sp+1)};s<=STACK;end
 8'hb0:begin irq_mask<=1;s<=RETIRE;end
 8'hb1:begin irq_mask<=0;s<=RETIRE;end
 8'hb2:begin decimal_mode<=0;s<=RETIRE;end
 8'hb3:begin decimal_mode<=1;s<=RETIRE;end
 8'hb4:begin sp<=(mode==3&&!emu)?ix:{8'h01,ix[7:0]};s<=RETIRE;end
 8'hb5:begin if(mode==3&&!x8)begin ix<=sp;flags[1:0]<={sp[15],sp==0};end else begin ix<={8'b0,sp[7:0]};flags[1:0]<={sp[7],sp[7:0]==0};end s<=RETIRE;end
 8'hb6:begin ix<=8'(ix+8'd1);flags[0]<=(8'(ix+8'd1)==0);flags[1]<=(8'(ix+8'd1)>=8'h80);s<=RETIRE;end
 8'hb7:begin ix<=8'(ix-8'd1);flags[0]<=(8'(ix-8'd1)==0);flags[1]<=(8'(ix-8'd1)>=8'h80);s<=RETIRE;end
 8'hb8:begin iy<=8'(iy+8'd1);flags[0]<=(8'(iy+8'd1)==0);flags[1]<=(8'(iy+8'd1)>=8'h80);s<=RETIRE;end
 8'hb9:begin iy<=8'(iy-8'd1);flags[0]<=(8'(iy-8'd1)==0);flags[1]<=(8'(iy-8'd1)>=8'h80);s<=RETIRE;end
 8'hba:begin flags[3]<=0;s<=RETIRE;end
 8'hc0:begin if(flags[1]==1'b0)pc<={pc[31:16],16'(pc+{{24{imm[7]}},imm[7:0]})};s<=RETIRE;end
 8'hc1:begin if(flags[1]==1'b1)pc<={pc[31:16],16'(pc+{{24{imm[7]}},imm[7:0]})};s<=RETIRE;end
 8'hc2:begin if(flags[3]==1'b0)pc<={pc[31:16],16'(pc+{{24{imm[7]}},imm[7:0]})};s<=RETIRE;end
 8'hc3:begin if(flags[3]==1'b1)pc<={pc[31:16],16'(pc+{{24{imm[7]}},imm[7:0]})};s<=RETIRE;end
 8'hc4:begin if(flags[2]==1'b0)pc<={pc[31:16],16'(pc+{{24{imm[7]}},imm[7:0]})};s<=RETIRE;end
 8'hc5:begin if(flags[2]==1'b1)pc<={pc[31:16],16'(pc+{{24{imm[7]}},imm[7:0]})};s<=RETIRE;end
 8'hd0:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};opcode<=8'h84;data_second<=0;s<=DATA;end
 8'hd1:begin imm<=(mode==3)?((emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+ix)}:{16'b0,16'(dp+imm[7:0]+ix)}):{24'b0,8'(imm[7:0]+ix)};opcode<=8'h84;data_second<=0;s<=DATA;end
 8'hd2:begin imm<=(mode==3)?{8'b0,24'({dbr,imm[15:0]}+ix)}:{16'b0,16'(imm[15:0]+ix)};opcode<=8'h84;data_second<=0;s<=DATA;end
 8'hd3:begin imm<=(mode==3)?{8'b0,24'({dbr,imm[15:0]}+iy)}:{16'b0,16'(imm[15:0]+iy)};opcode<=8'h84;data_second<=0;s<=DATA;end
 8'hd4:begin imm<=(mode==3)?{16'b0,16'(dp+imm[7:0])}:{24'b0,imm[7:0]};opcode<=8'h85;data_second<=0;s<=DATA;end
 8'hd5:begin imm<=(mode==3)?((emu&&dp[7:0]==0)?{16'b0,dp[15:8],8'(imm+ix)}:{16'b0,16'(dp+imm[7:0]+ix)}):{24'b0,8'(imm[7:0]+ix)};opcode<=8'h85;data_second<=0;s<=DATA;end
 8'hd6:begin imm<=(mode==3)?{8'b0,24'({dbr,imm[15:0]}+ix)}:{16'b0,16'(imm[15:0]+ix)};opcode<=8'h85;data_second<=0;s<=DATA;end
 8'hd7:begin imm<=(mode==3)?{8'b0,24'({dbr,imm[15:0]}+iy)}:{16'b0,16'(imm[15:0]+iy)};opcode<=8'h85;data_second<=0;s<=DATA;end
 8'he7,8'he8,8'he9,8'hea,8'heb,8'hec,8'hed,8'hee,8'hef,8'hf0:begin
 stack_second<=0;stack_push<=(opcode==8'he7||opcode==8'he9||opcode==8'heb||opcode==8'hed||opcode==8'hef||opcode==8'hf0);
 stack_wide<=(opcode==8'he9||opcode==8'hea||opcode==8'hef||opcode==8'hf0||((opcode==8'heb||opcode==8'hec||opcode==8'hed||opcode==8'hee)&&!x8));
 case(opcode)
 8'he7:stack_value<={8'b0,flags[1],flags[3],(mode!=3||emu)?1'b1:m8,(mode!=3||emu)?1'b1:x8,decimal_mode,irq_mask,flags[0],flags[2]};
 8'he9:stack_value<=16'(pc-1);
 8'heb:stack_value<=ix;
 8'hed:stack_value<=iy;
 8'hef:stack_value<=imm[15:0];
 8'hf0:stack_value<=16'(pc+{{16{imm[15]}},imm[15:0]});
 default:stack_value<=0;endcase
 if(opcode==8'he8||opcode==8'hea||opcode==8'hec||opcode==8'hee)sp<=(mode==3&&!emu)?sp+16'd1:{8'h01,8'(sp[7:0]+1)};
 s<=STACK;end
 8'he5,8'he6:begin stack_push<=opcode==8'he5;stack_wide<=mode==3&&!m8;stack_second<=0;stack_value<=acc[15:0];if(opcode==8'he6)sp<=(mode==3&&!emu)?sp+16'd1:{8'h01,8'(sp[7:0]+1)};s<=STACK;end
 8'he4:begin emu<=flags[2];flags[2]<=emu;if(flags[2])begin sp[15:8]<=8'h01;m8<=1;x8<=1;ix[15:8]<=0;iy[15:8]<=0;end s<=RETIRE;end
 8'he0:begin pc<={pc[31:16],16'(pc+{{24{imm[7]}},imm[7:0]})};s<=RETIRE;end
 8'he1:begin pc<={pc[31:16],16'(pc+{{16{imm[15]}},imm[15:0]})};s<=RETIRE;end
 8'he2:begin begin if(!emu&&imm[5])m8<=0;if(!emu&&imm[4])x8<=0; if(imm[0])flags[2]<=0;if(imm[1])flags[0]<=0;if(imm[2])irq_mask<=0;if(imm[3])decimal_mode<=0;if(imm[6])flags[3]<=0;if(imm[7])flags[1]<=0;s<=RETIRE;end end
 8'he3:begin if(imm[5])m8<=1;if(imm[4])begin x8<=1;ix[15:8]<=0;iy[15:8]<=0;end if(imm[0])flags[2]<=1;if(imm[1])flags[0]<=1;if(imm[2])irq_mask<=1;if(imm[3])decimal_mode<=1;if(imm[6])flags[3]<=1;if(imm[7])flags[1]<=1;s<=RETIRE;end
 8'ha0:begin if(mode==3&&!x8)begin ix<=imm[15:0];flags[1:0]<={imm[15],imm[15:0]==0};end else begin ix<= {8'b0,imm[7:0]};flags[1:0]<={imm[7],imm[7:0]==0};end s<=RETIRE;end
 8'ha1:begin if(mode==3&&!x8)begin iy<=imm[15:0];flags[1:0]<={imm[15],imm[15:0]==0};end else begin iy<= {8'b0,imm[7:0]};flags[1:0]<={imm[7],imm[7:0]==0};end s<=RETIRE;end
 8'ha2:begin ix<=acc[7:0];flags[1:0]<={acc[7],acc[7:0]==0};s<=RETIRE;end
 8'ha3:begin iy<=acc[7:0];flags[1:0]<={acc[7],acc[7:0]==0};s<=RETIRE;end
 8'ha4:begin acc<={24'b0,ix[7:0]};flags[1:0]<={ix[7],ix==0};s<=RETIRE;end
 8'ha5:begin acc<={24'b0,iy[7:0]};flags[1:0]<={iy[7],iy==0};s<=RETIRE;end
 8'hae,8'hd8,8'hd9:s<=EXEC;
 8'h80:begin if(mode==3&&!m8)begin acc<={16'b0,imm[15:0]};flags[1:0]<={imm[15],imm[15:0]==0};end else begin if(mode==3)acc[7:0]<=imm[7:0];else acc<={24'b0,imm[7:0]};flags[1:0]<={imm[7],imm[7:0]==0};end s<=RETIRE;end
 8'h81,8'h82,8'h83,8'h8b,8'h8c,8'h96,8'h97:s<=EXEC;
 8'h84,8'h85:begin data_second<=0;s<=DATA;end
 8'h86:begin pc<={pc[31:16],imm[15:0]};s<=RETIRE;end
 8'h87,8'h88:begin if(flags[0]==(opcode==8'h87))pc<={pc[31:16],16'(pc+{{24{imm[7]}},imm[7:0]})};s<=RETIRE;end
 8'h89,8'h8a:begin flags[2]<=opcode==8'h8a;s<=RETIRE;end
 8'h90:begin acc<={16'b0,imm[15:0]};s<=RETIRE;end
 8'h91:begin gx<=imm[15:0];s<=RETIRE;end
 8'h92:begin gy<=imm[15:0];s<=RETIRE;end
 8'h93:begin alt1<=1;s<=RETIRE;end
 8'h94:if(gx>7||gy>7)s<=ERR;else s<=PLOT;
 8'h95:begin gc<=acc[7:0];s<=RETIRE;end
 8'h00:s<=HALT;8'h01:s<=RETIRE;
 8'h10,8'h11,8'h12:begin acc<=imm;flags<={2'b00,imm[31],imm==0};s<=RETIRE;end
 8'h20,8'h21,8'h22,8'h23,8'h24,8'h25,8'h26,8'h27:s<=EXEC;
 8'h30,8'h31:begin data_second<=0;s<=DATA;end
 8'h60,8'h61:s<=PLOT;
 8'h40:begin pc<=imm;s<=RETIRE;end
 8'h41:begin if(flags[0])pc<=imm;s<=RETIRE;end
 8'h42:begin if(!flags[0])pc<=imm;s<=RETIRE;end
 8'h50:if(in_irq)begin pc<=epc;acc<=saved_acc;flags<=saved_flags;in_irq<=0;s<=RETIRE;end else s<=ERR;
 default:s<=ERR;endcase
 EXEC:if(cmd_ready)s<=EWAIT;
 EWAIT:if(result_valid)begin if(alu_fault)s<=ERR;else if(mode==1||mode==3)begin
 if(mode==3&&decimal_mode&&(opcode==8'h8b||opcode==8'h8c))s<=ERR;
 else begin
 if(opcode!=8'hae&&opcode!=8'hd8&&opcode!=8'hd9)begin if(mode==3&&!m8)acc[15:0]<=result[15:0];else acc[7:0]<=result[7:0];end
 if(mode==3&&((opcode==8'hd8||opcode==8'hd9)?!x8:!m8))begin flags[1:0]<={result[15],result[15:0]==0};if(opcode==8'h8b)flags[2]<=result[16];if(opcode==8'h8b||opcode==8'h8c)flags[3]<=((acc[15]^result[15])&(opcode==8'h8b?!(acc[15]^imm[15]):(acc[15]^imm[15])));end
 else begin flags[1:0]<={result[7],result[7:0]==0};if(opcode==8'h8b)flags[2]<=result[8];if(opcode==8'h8b||opcode==8'h8c)flags[3]<=((acc[7]^result[7])&(opcode==8'h8b?!(acc[7]^imm[7]):(acc[7]^imm[7])));end
 if(opcode==8'h8c||opcode==8'hae||opcode==8'hd8||opcode==8'hd9)flags[2]<=a>=b;s<=RETIRE;end end
 else if(mode==2)begin acc<={16'b0,result[15:0]};flags[1:0]<={result[15],result[15:0]==0};flags[2]<=opcode==8'h96?result[16]:a>=b;flags[3]<=opcode==8'h96?((a[15]==b[15])&&(result[15]!=a[15])):((a[15]!=b[15])&&(result[15]!=a[15]));s<=RETIRE;end
 else if(opcode==8'h27&&!second)begin temp<=result[31:0];second<=1;s<=EXEC;end else begin
 acc<=result[31:0];flags[0]<=result[31:0]==0;flags[1]<=result[31];flags[2]<=0;flags[3]<=0;
 if(opcode==8'h20||opcode==8'h27)begin flags[2]<=result[32];flags[3]<=(a[31]==b[31])&&(result[31]!=a[31]);end
 if(opcode==8'h21)begin flags[2]<=a>=b;flags[3]<=(a[31]!=b[31])&&(result[31]!=a[31]);end
 s<=RETIRE;end end
 DATA:if(mem_ready)s<=DWAIT;
 DWAIT:if(mem_rsp_valid)begin if(mem_fault)s<=ERR;else if(opcode==8'had)begin
 if(qwide&&!data_second)begin data_lo<=mem_rdata;data_second<=1;s<=DATA;end
 else if(qwrite)begin data_second<=0;s<=RETIRE;end
 else begin data_second<=0;case(qkind)
 13,14:begin flags[0]<=qwide?((acc[15:0]&qread)==0):((acc[7:0]&qread[7:0])==0);qvalue<=qresult;qwrite<=1;s<=DATA;end
 0,1,2,3,4,5:begin qvalue<=qresult;qwrite<=1;flags[1:0]<={qwide?qresult[15]:qresult[7],qresult==0};if(qkind<4)flags[2]<=qcarry;s<=DATA;end
 6,7:begin if(qkind==6)ix<=qread;else iy<=qread;flags[1:0]<={qwide?qread[15]:qread[7],qread==0};s<=RETIRE;end
 10,11:begin flags[2]<=qcarry;flags[1:0]<={qwide?qresult[15]:qresult[7],qresult==0};s<=RETIRE;end
 12:begin flags[0]<=qwide?((acc[15:0]&qread)==0):((acc[7:0]&qread[7:0])==0);flags[1]<=qwide?qread[15]:qread[7];flags[3]<=qwide?qread[14]:qread[6];s<=RETIRE;end
 default:s<=ERR;endcase end end else if(opcode==8'haf)begin if(mode==3&&!m8&&!data_second)begin data_lo<=mem_rdata;data_second<=1;s<=DATA;end else begin imm<=(mode==3&&!m8)?{16'b0,mem_rdata,data_lo}:{24'b0,mem_rdata};opcode<=mem_math_op(raw);data_second<=0;s<=EXEC;end end else if(mode==3&&!m8&&(opcode==8'h84||opcode==8'h85)&&!data_second)begin data_lo<=mem_rdata;data_second<=1;s<=DATA;end else begin
 if(opcode==8'h84)begin if(mode==3&&!m8)begin acc<={16'b0,mem_rdata,data_lo};flags[1:0]<={mem_rdata[7],{mem_rdata,data_lo}==0};end else begin if(mode==3)acc[7:0]<=mem_rdata;else acc<={24'b0,mem_rdata};flags[1:0]<={mem_rdata[7],mem_rdata==0};end end
 else if(opcode==8'h30)begin acc<={24'b0,mem_rdata};flags<={3'b000,mem_rdata==0};end data_second<=0;s<=RETIRE;end end
 FRAME:if(mem_ready)s<=FRAMEWAIT;
 FRAMEWAIT:if(mem_rsp_valid)begin if(mem_fault)s<=ERR;else if(fp)begin sp<=(mode==3&&!emu)?sp-16'd1:{8'h01,8'(sp-1)};if(fi!=0)begin fi<=fi-1'b1;s<=FRAME;end else if(opcode==8'hf6)begin pc<={8'b0,imm[23:0]};s<=RETIRE;end else begin irq_mask<=1;if(mode==3)decimal_mode<=0;vh<=0;s<=VREAD;end end else begin fr[fi*8+:8]<=mem_rdata;if(fi+1<fn)begin fi<=fi+1'b1;sp<=(mode==3&&!emu)?sp+16'd1:{8'h01,8'(sp+1)};s<=FRAME;end else begin if(opcode==8'hf7)pc<={8'b0,mem_rdata,16'(fr[15:0]+1)};else begin pc<=(mode==3&&!emu)?{8'b0,mem_rdata,fr[23:8]}:{16'b0,mem_rdata,fr[15:8]};flags<={fr[6],fr[0],fr[7],fr[1]};irq_mask<=fr[2];decimal_mode<=fr[3];if(mode==3&&!emu)begin m8<=fr[5];x8<=fr[4];if(fr[4])begin ix[15:8]<=0;iy[15:8]<=0;end end end s<=RETIRE;end end end
 R304READ:if(mem_ready)s<=R304RWAIT;
 R304RWAIT:if(mem_rsp_valid)begin if(mem_fault)s<=ERR;else begin r304byte<=mem_rdata;s<=R304WRITE;end end
 R304WRITE:if(mem_ready)s<=R304WWAIT;
 R304WWAIT:if(mem_rsp_valid)begin if(mem_fault)s<=ERR;else begin
 dbr<=r304banks[7:0];acc[15:0]<=acc[15:0]-1'b1;
 if(raw==8'h44)begin ix<=ix-1'b1;iy<=iy-1'b1;end else begin ix<=ix+1'b1;iy<=iy+1'b1;end
 if(acc[15:0]!=0)pc[15:0]<=pc[15:0]-16'd3;
 s<=RETIRE;end end
 R303WAI:if(irq)s<=BOUNDARY;
 R303PTR:if(mem_ready)s<=R303WAIT;
 R303WAIT:if(mem_rsp_valid)begin
 if(mem_fault)s<=ERR;
 else if(r303phase==0)begin r303pointer[7:0]<=mem_rdata;r303phase<=1;s<=R303PTR;end
 else if(r303phase==1 && raw!=8'h7c && raw!=8'hfc && raw[4:0]!=5'h13)begin r303pointer[15:8]<=mem_rdata;r303phase<=2;s<=R303PTR;end
 else if(raw==8'h7c)begin pc[15:0]<={mem_rdata,r303pointer[7:0]};s<=RETIRE;end
 else if(raw==8'hdc)begin pc<={8'b0,mem_rdata,r303pointer};s<=RETIRE;end
 else if(raw==8'hfc)begin imm[15:0]<={mem_rdata,r303pointer[7:0]};stack_value<=16'(pc-1);stack_push<=1;stack_wide<=1;stack_second<=0;opcode<=8'he9;s<=STACK;end
 else begin
 if(raw[4:0]==5'h13)imm<={8'b0,24'({dbr,mem_rdata,r303pointer[7:0]}+iy)};
 else imm<={8'b0,24'({mem_rdata,r303pointer}+(raw[4:0]==5'h17?iy:16'b0))};
 data_second<=0;
 case(raw[7:5]) 3'd4:opcode<=8'h85;3'd5:opcode<=8'h84;default:opcode<=8'haf;endcase
 s<=DATA;end end
 VREAD:if(mem_ready)s<=VWAIT;
 VWAIT:if(mem_rsp_valid)begin if(mem_fault)s<=ERR;else if(!vh)begin vl<=mem_rdata;vh<=1;s<=VREAD;end else if(opcode==8'had&&raw==8'h6c)begin pc<={pc[31:16],mem_rdata,vl};s<=RETIRE;end else if(opcode==8'hac)begin imm<= (mode==3)?{8'b0,24'({dbr,mem_rdata,vl}+(raw[4:0]==5'h11?iy:0))}:{16'b0,16'({mem_rdata,vl}+(raw[4:0]==5'h11?iy:0))};data_second<=0;case(raw[7:5]) 3'd4:opcode<=8'h85;3'd5:opcode<=8'h84;default:opcode<=8'haf;endcase s<=DATA;end else if(opcode==8'hfc)begin stack_value<={mem_rdata,vl};stack_push<=1;stack_wide<=1;stack_second<=0;s<=STACK;end else begin pc<={16'b0,mem_rdata,vl};s<=BOUNDARY;end end
 STACK:if(mem_ready)s<=STACKWAIT;
 STACKWAIT:if(mem_rsp_valid)begin if(mem_fault)s<=ERR;else if(stack_push)begin sp<=(mode==3&&!emu)?sp-16'd1:{8'h01,8'(sp[7:0]-1)};if(stack_wide&&!stack_second)begin stack_second<=1;s<=STACK;end else begin if(opcode==8'he9)pc<={pc[31:16],imm[15:0]};s<=RETIRE;end end else if(stack_wide&&!stack_second)begin stack_value[7:0]<=mem_rdata;sp<=(mode==3&&!emu)?sp+16'd1:{8'h01,8'(sp[7:0]+1)};stack_second<=1;s<=STACK;end else begin
 if(opcode==8'hf2)begin dbr<=mem_rdata;flags[1:0]<={mem_rdata[7],mem_rdata==0};end else if(opcode==8'hf4)begin dp<={mem_rdata,stack_value[7:0]};flags[1:0]<={mem_rdata[7],{mem_rdata,stack_value[7:0]}==0};end else if(opcode==8'he8)begin flags<={mem_rdata[6],mem_rdata[0],mem_rdata[7],mem_rdata[1]};irq_mask<=mem_rdata[2];decimal_mode<=mem_rdata[3];if(mode==3&&!emu)begin m8<=mem_rdata[5];x8<=mem_rdata[4];if(mem_rdata[4])begin ix[15:8]<=0;iy[15:8]<=0;end end end
 else if(opcode==8'hea)pc<={pc[31:16],16'({mem_rdata,stack_value[7:0]}+16'd1)};
 else if(opcode==8'hec||opcode==8'hee)begin if(opcode==8'hec)ix<=stack_wide?{mem_rdata,stack_value[7:0]}:{8'b0,mem_rdata};else iy<=stack_wide?{mem_rdata,stack_value[7:0]}:{8'b0,mem_rdata};flags[1:0]<={mem_rdata[7],stack_wide?({mem_rdata,stack_value[7:0]}==0):(mem_rdata==0)};end
 else if(stack_wide)begin acc<={16'b0,mem_rdata,stack_value[7:0]};flags[1:0]<={mem_rdata[7],{mem_rdata,stack_value[7:0]}==0};end else begin if(mode==3)acc[7:0]<=mem_rdata;else acc<={24'b0,mem_rdata};flags[1:0]<={mem_rdata[7],mem_rdata==0};end s<=RETIRE;end end

 PLOT:if(!plot_busy)s<=PWAIT;
 PWAIT:if(plot_done)begin if(plot_fault)s<=ERR;else begin if(mode==2)begin if(alt1)begin acc<={24'b0,pixel_result};flags[1:0]<={1'b0,pixel_result==0};end else gx<=gx+1'b1;alt1<=0;end else if(opcode==8'h61)begin acc<={24'b0,pixel_result};flags<={3'b0,pixel_result==0};end s<=RETIRE;end end
 RETIRE:s<=BOUNDARY;HALT:s<=HALT;ERR:s<=ERR;default:s<=ERR;endcase end end
endmodule


// Rev 0.52 native autonomous SoC path. Six external PAM clients.
module ges80_top #(parameter PAW=26)(input logic clk,reset_n,power_good,enable,irq,
 input logic [31:0] reset_vector,irq_vector,
 input logic [1:0] profile,input logic [31:0] gsu_tile_base,input logic [3:0] gsu_bpp,output logic irq_ack,halted,fault,retired,
 output logic [31:0] pc,acc,output logic [3:0] flags,
 input logic [13:0] req_valid,req_write,input logic [13:0][31:0] req_addr,input logic [13:0][7:0] req_data,
 output logic [13:0] req_ready,rsp_valid,rsp_fault,output logic [7:0] rsp_data,input logic [13:0] rsp_ready,
 output logic medium_request,medium_write,output logic [PAW-1:0] medium_address,output logic [3:0] medium_wstate,
 input logic medium_ready,medium_fault,input logic [31:0] pulse_width,pulse_reference);
 logic run;assign run=reset_n&power_good;
 logic [15:0] qv,qw,qr,sv,sf,sr;logic [15:0][31:0] qa;logic [15:0][7:0] qd;
 logic ps,pxread,pbusy,pdone,pfault,pv,pm,pr,rvp,rfp,rrp;
 logic [31:0] tile,pa; logic [2:0] x,y; logic [3:0] bpp; logic [7:0] color,pixel,mask,value,rd;
 logic cv,cr,rv,rr,af;logic [3:0] op;logic [31:0] a,b,c;logic [63:0] result;
 assign qv[15:2]=req_valid;assign qw[15:2]=req_write;assign qa[15:2]=req_addr;assign qd[15:2]=req_data;assign sr[15:2]=rsp_ready;
 assign req_ready=qr[15:2];assign rsp_valid=sv[15:2];assign rsp_fault=sf[15:2];
 ges80_microsequencer seq(.clk(clk),.reset_n(run),.enable(enable),.irq(irq),.reset_vector(reset_vector),.irq_vector(irq_vector),.profile(profile),.gsu_tile_base(gsu_tile_base),.gsu_bpp(gsu_bpp),.irq_ack(irq_ack),.halted(halted),.fault(fault),.retired(retired),.pc(pc),.acc(acc),.flags(flags),.mem_valid(qv[0]),.mem_write(qw[0]),.mem_addr(qa[0]),.mem_wdata(qd[0]),.mem_ready(qr[0]),.mem_rsp_valid(sv[0]),.mem_fault(sf[0]),.mem_rdata(rsp_data),.mem_rsp_ready(sr[0]),.cmd_valid(cv),.cmd_op(op),.a(a),.b(b),.c(c),.cmd_ready(cr),.result_valid(rv),.alu_fault(af),.result(result),.result_ready(rr),.plot_start(ps),.plot_read(pxread),.tile_base(tile),.pixel_x(x),.pixel_y(y),.pixel_bpp(bpp),.pixel_color(color),.plot_busy(pbusy),.plot_done(pdone),.plot_fault(pfault),.pixel_result(pixel));
 ges80_native_storage #(.PAW(PAW)) storage(.clk(clk),.reset_n(run),.power_good(power_good),.cmd_valid(cv),.cmd_ready(cr),.cmd_op(op),.a(a),.b(b),.c(c),.result_valid(rv),.result_ready(rr),.result(result),.fault(af),.req_valid(qv),.req_write(qw),.req_addr(qa),.req_data(qd),.req_ready(qr),.rsp_valid(sv),.rsp_fault(sf),.rsp_data(rsp_data),.rsp_ready(sr),.medium_request(medium_request),.medium_write(medium_write),.medium_address(medium_address),.medium_wstate(medium_wstate),.medium_ready(medium_ready),.medium_fault(medium_fault),.pulse_width(pulse_width),.pulse_reference(pulse_reference));
gsu_plot geoxel(.clk(clk),.reset_n(run),.start(ps),.read_pixel(pxread),.tile_base(tile),.x(x),.y(y),.bpp(bpp),.color(color),.busy(pbusy),.done(pdone),.fault(pfault),.pixel(pixel),.req_valid(pv),.modify(pm),.address(pa),.mask(mask),.value(value),.req_ready(pr),.rsp_valid(rvp),.rsp_fault(rfp),.rsp_data(rd),.rsp_ready(rrp));
 gsu_pixel_cache geoxel_pam(.clk(clk),.reset_n(run),.req_valid(pv),.modify(pm),.address(pa),.mask(mask),.value(value),.req_ready(pr),.rsp_valid(rvp),.rsp_fault(rfp),.rsp_data(rd),.rsp_ready(rrp),.pam_valid(qv[1]),.pam_write(qw[1]),.pam_addr(qa[1]),.pam_wdata(qd[1]),.pam_ready(qr[1]),.pam_rsp_valid(sv[1]),.pam_fault(sf[1]),.pam_rdata(rsp_data),.pam_rsp_ready(sr[1]));
endmodule


// PLOT/RPIX bitplane primitive for caller-resolved tile address, NOT full GSU screen mapping.
module gsu_plot(input logic clk,reset_n,start,read_pixel,input logic [31:0] tile_base,
 input logic [2:0] x,y,input logic [3:0] bpp,input logic [7:0] color,
 output logic busy,done,fault,output logic [7:0] pixel,
 output logic req_valid,modify,output logic [31:0] address,output logic [7:0] mask,value,
 input logic req_ready,rsp_valid,rsp_fault,input logic [7:0] rsp_data,output logic rsp_ready);
 typedef enum logic [1:0]{IDLE,SEND,WAIT_RSP,OUT} st;st state;
 logic [31:0] base_q;logic [2:0] xq,yq,plane;logic [3:0] depth;logic [7:0] cq;logic r;
 assign busy=state!=IDLE;assign done=state==OUT;assign req_valid=reset_n&&state==SEND;assign rsp_ready=reset_n&&state==WAIT_RSP;
 assign modify=!r;assign address=base_q+{27'b0,plane[2:1],3'b0}*2+{28'b0,yq,1'b0}+{31'b0,plane[0]};
 assign mask=8'h80>>xq;assign value=cq[plane]?mask:0;
 always_ff @(posedge clk or negedge reset_n)begin
 if(!reset_n)begin state<=IDLE;base_q<=0;xq<=0;yq<=0;plane<=0;depth<=0;cq<=0;r<=0;pixel<=0;fault<=0;end else case(state)
 IDLE:if(start)begin base_q<=tile_base;xq<=x;yq<=y;depth<=bpp;cq<=color;r<=read_pixel;plane<=0;pixel<=0;fault<=0;
 if((bpp!=2&&bpp!=4&&bpp!=8)||tile_base>32'hffffffc0)begin fault<=1;state<=OUT;end else state<=SEND;end
 SEND:if(req_ready)state<=WAIT_RSP;
 WAIT_RSP:if(rsp_valid)begin if(rsp_fault)begin fault<=1;state<=OUT;end else begin if(r)pixel[plane]<=|(rsp_data&mask);if({1'b0,plane}+4'd1==depth)state<=OUT;else begin plane<=plane+1'b1;state<=SEND;end end end
 OUT:state<=IDLE;default:state<=IDLE;endcase end
endmodule


// Single-byte PAM read/modify/write adapter. No pixel payload cache arrays.
// Serialized, exclusive access required across read/write; multi-byte pixel not atomic.
module gsu_pixel_cache(input logic clk,reset_n,req_valid,modify,input logic [31:0] address,input logic [7:0] mask,value,
 output logic req_ready,rsp_valid,rsp_fault,output logic [7:0] rsp_data,input logic rsp_ready,
 output logic pam_valid,pam_write,output logic [31:0] pam_addr,output logic [7:0] pam_wdata,
 input logic pam_ready,pam_rsp_valid,pam_fault,input logic [7:0] pam_rdata,output logic pam_rsp_ready);
 typedef enum logic [2:0]{IDLE,RREQ,RWAIT,WREQ,WWAIT,OUT} st;st state;
 logic m;logic [7:0] mask_q,value_q;
 assign req_ready=reset_n&&state==IDLE;assign rsp_valid=reset_n&&state==OUT;
 assign pam_valid=reset_n&&(state==RREQ||state==WREQ);assign pam_write=state==WREQ;
 assign pam_rsp_ready=reset_n&&(state==RWAIT||state==WWAIT);
 always_ff @(posedge clk or negedge reset_n)begin
 if(!reset_n)begin state<=IDLE;m<=0;mask_q<=0;value_q<=0;pam_addr<=0;pam_wdata<=0;rsp_fault<=0;rsp_data<=0;end else case(state)
 IDLE:if(req_valid)begin pam_addr<=address;mask_q<=mask;value_q<=value;m<=modify;rsp_fault<=0;state<=RREQ;end
 RREQ:if(pam_ready)state<=RWAIT;
 RWAIT:if(pam_rsp_valid)begin rsp_data<=pam_rdata;rsp_fault<=pam_fault;if(m&&!pam_fault)begin pam_wdata<=(pam_rdata&~mask_q)|(value_q&mask_q);state<=WREQ;end else state<=OUT;end
 WREQ:if(pam_ready)state<=WWAIT;
 WWAIT:if(pam_rsp_valid)begin rsp_fault<=pam_fault;state<=OUT;end
 OUT:if(rsp_ready)state<=IDLE;
 default:state<=IDLE;endcase end
endmodule

// Diagnostic opcode classification only, not an execution engine.
module ges80_65816_classify(input logic [7:0] opcode,output logic [6:0] family);
always_comb begin
case(opcode)
8'h00:family=7'd11; // BRK
8'h01:family=7'd41; // ORA
8'h02:family=7'd20; // COP
8'h03:family=7'd41; // ORA
8'h04:family=7'd80; // TSB
8'h05:family=7'd41; // ORA
8'h06:family=7'd2; // ASL
8'h07:family=7'd41; // ORA
8'h08:family=7'd49; // PHP
8'h09:family=7'd41; // ORA
8'h0a:family=7'd2; // ASL
8'h0b:family=7'd47; // PHD
8'h0c:family=7'd80; // TSB
8'h0d:family=7'd41; // ORA
8'h0e:family=7'd2; // ASL
8'h0f:family=7'd41; // ORA
8'h10:family=7'd9; // BPL
8'h11:family=7'd41; // ORA
8'h12:family=7'd41; // ORA
8'h13:family=7'd41; // ORA
8'h14:family=7'd79; // TRB
8'h15:family=7'd41; // ORA
8'h16:family=7'd2; // ASL
8'h17:family=7'd41; // ORA
8'h18:family=7'd15; // CLC
8'h19:family=7'd41; // ORA
8'h1a:family=7'd27; // INC
8'h1b:family=7'd77; // TCS
8'h1c:family=7'd79; // TRB
8'h1d:family=7'd41; // ORA
8'h1e:family=7'd2; // ASL
8'h1f:family=7'd41; // ORA
8'h20:family=7'd33; // JSR
8'h21:family=7'd1; // AND
8'h22:family=7'd32; // JSL
8'h23:family=7'd1; // AND
8'h24:family=7'd6; // BIT
8'h25:family=7'd1; // AND
8'h26:family=7'd59; // ROL
8'h27:family=7'd1; // AND
8'h28:family=7'd55; // PLP
8'h29:family=7'd1; // AND
8'h2a:family=7'd59; // ROL
8'h2b:family=7'd54; // PLD
8'h2c:family=7'd6; // BIT
8'h2d:family=7'd1; // AND
8'h2e:family=7'd59; // ROL
8'h2f:family=7'd1; // AND
8'h30:family=7'd7; // BMI
8'h31:family=7'd1; // AND
8'h32:family=7'd1; // AND
8'h33:family=7'd1; // AND
8'h34:family=7'd6; // BIT
8'h35:family=7'd1; // AND
8'h36:family=7'd59; // ROL
8'h37:family=7'd1; // AND
8'h38:family=7'd65; // SEC
8'h39:family=7'd1; // AND
8'h3a:family=7'd23; // DEC
8'h3b:family=7'd81; // TSC
8'h3c:family=7'd6; // BIT
8'h3d:family=7'd1; // AND
8'h3e:family=7'd59; // ROL
8'h3f:family=7'd1; // AND
8'h40:family=7'd61; // RTI
8'h41:family=7'd26; // EOR
8'h42:family=7'd89; // WDM
8'h43:family=7'd26; // EOR
8'h44:family=7'd39; // MVP
8'h45:family=7'd26; // EOR
8'h46:family=7'd37; // LSR
8'h47:family=7'd26; // EOR
8'h48:family=7'd45; // PHA
8'h49:family=7'd26; // EOR
8'h4a:family=7'd37; // LSR
8'h4b:family=7'd48; // PHK
8'h4c:family=7'd31; // JMP
8'h4d:family=7'd26; // EOR
8'h4e:family=7'd37; // LSR
8'h4f:family=7'd26; // EOR
8'h50:family=7'd13; // BVC
8'h51:family=7'd26; // EOR
8'h52:family=7'd26; // EOR
8'h53:family=7'd26; // EOR
8'h54:family=7'd38; // MVN
8'h55:family=7'd26; // EOR
8'h56:family=7'd37; // LSR
8'h57:family=7'd26; // EOR
8'h58:family=7'd17; // CLI
8'h59:family=7'd26; // EOR
8'h5a:family=7'd51; // PHY
8'h5b:family=7'd76; // TCD
8'h5c:family=7'd30; // JML
8'h5d:family=7'd26; // EOR
8'h5e:family=7'd37; // LSR
8'h5f:family=7'd26; // EOR
8'h60:family=7'd63; // RTS
8'h61:family=7'd0; // ADC
8'h62:family=7'd44; // PER
8'h63:family=7'd0; // ADC
8'h64:family=7'd73; // STZ
8'h65:family=7'd0; // ADC
8'h66:family=7'd60; // ROR
8'h67:family=7'd0; // ADC
8'h68:family=7'd52; // PLA
8'h69:family=7'd0; // ADC
8'h6a:family=7'd60; // ROR
8'h6b:family=7'd62; // RTL
8'h6c:family=7'd31; // JMP
8'h6d:family=7'd0; // ADC
8'h6e:family=7'd60; // ROR
8'h6f:family=7'd0; // ADC
8'h70:family=7'd14; // BVS
8'h71:family=7'd0; // ADC
8'h72:family=7'd0; // ADC
8'h73:family=7'd0; // ADC
8'h74:family=7'd73; // STZ
8'h75:family=7'd0; // ADC
8'h76:family=7'd60; // ROR
8'h77:family=7'd0; // ADC
8'h78:family=7'd67; // SEI
8'h79:family=7'd0; // ADC
8'h7a:family=7'd57; // PLY
8'h7b:family=7'd78; // TDC
8'h7c:family=7'd31; // JMP
8'h7d:family=7'd0; // ADC
8'h7e:family=7'd60; // ROR
8'h7f:family=7'd0; // ADC
8'h80:family=7'd10; // BRA
8'h81:family=7'd69; // STA
8'h82:family=7'd12; // BRL
8'h83:family=7'd69; // STA
8'h84:family=7'd72; // STY
8'h85:family=7'd69; // STA
8'h86:family=7'd71; // STX
8'h87:family=7'd69; // STA
8'h88:family=7'd25; // DEY
8'h89:family=7'd6; // BIT
8'h8a:family=7'd83; // TXA
8'h8b:family=7'd46; // PHB
8'h8c:family=7'd72; // STY
8'h8d:family=7'd69; // STA
8'h8e:family=7'd71; // STX
8'h8f:family=7'd69; // STA
8'h90:family=7'd3; // BCC
8'h91:family=7'd69; // STA
8'h92:family=7'd69; // STA
8'h93:family=7'd69; // STA
8'h94:family=7'd72; // STY
8'h95:family=7'd69; // STA
8'h96:family=7'd71; // STX
8'h97:family=7'd69; // STA
8'h98:family=7'd86; // TYA
8'h99:family=7'd69; // STA
8'h9a:family=7'd84; // TXS
8'h9b:family=7'd85; // TXY
8'h9c:family=7'd73; // STZ
8'h9d:family=7'd69; // STA
8'h9e:family=7'd73; // STZ
8'h9f:family=7'd69; // STA
8'ha0:family=7'd36; // LDY
8'ha1:family=7'd34; // LDA
8'ha2:family=7'd35; // LDX
8'ha3:family=7'd34; // LDA
8'ha4:family=7'd36; // LDY
8'ha5:family=7'd34; // LDA
8'ha6:family=7'd35; // LDX
8'ha7:family=7'd34; // LDA
8'ha8:family=7'd75; // TAY
8'ha9:family=7'd34; // LDA
8'haa:family=7'd74; // TAX
8'hab:family=7'd53; // PLB
8'hac:family=7'd36; // LDY
8'had:family=7'd34; // LDA
8'hae:family=7'd35; // LDX
8'haf:family=7'd34; // LDA
8'hb0:family=7'd4; // BCS
8'hb1:family=7'd34; // LDA
8'hb2:family=7'd34; // LDA
8'hb3:family=7'd34; // LDA
8'hb4:family=7'd36; // LDY
8'hb5:family=7'd34; // LDA
8'hb6:family=7'd35; // LDX
8'hb7:family=7'd34; // LDA
8'hb8:family=7'd18; // CLV
8'hb9:family=7'd34; // LDA
8'hba:family=7'd82; // TSX
8'hbb:family=7'd87; // TYX
8'hbc:family=7'd36; // LDY
8'hbd:family=7'd34; // LDA
8'hbe:family=7'd35; // LDX
8'hbf:family=7'd34; // LDA
8'hc0:family=7'd22; // CPY
8'hc1:family=7'd19; // CMP
8'hc2:family=7'd58; // REP
8'hc3:family=7'd19; // CMP
8'hc4:family=7'd22; // CPY
8'hc5:family=7'd19; // CMP
8'hc6:family=7'd23; // DEC
8'hc7:family=7'd19; // CMP
8'hc8:family=7'd29; // INY
8'hc9:family=7'd19; // CMP
8'hca:family=7'd24; // DEX
8'hcb:family=7'd88; // WAI
8'hcc:family=7'd22; // CPY
8'hcd:family=7'd19; // CMP
8'hce:family=7'd23; // DEC
8'hcf:family=7'd19; // CMP
8'hd0:family=7'd8; // BNE
8'hd1:family=7'd19; // CMP
8'hd2:family=7'd19; // CMP
8'hd3:family=7'd19; // CMP
8'hd4:family=7'd43; // PEI
8'hd5:family=7'd19; // CMP
8'hd6:family=7'd23; // DEC
8'hd7:family=7'd19; // CMP
8'hd8:family=7'd16; // CLD
8'hd9:family=7'd19; // CMP
8'hda:family=7'd50; // PHX
8'hdb:family=7'd70; // STP
8'hdc:family=7'd30; // JML
8'hdd:family=7'd19; // CMP
8'hde:family=7'd23; // DEC
8'hdf:family=7'd19; // CMP
8'he0:family=7'd21; // CPX
8'he1:family=7'd64; // SBC
8'he2:family=7'd68; // SEP
8'he3:family=7'd64; // SBC
8'he4:family=7'd21; // CPX
8'he5:family=7'd64; // SBC
8'he6:family=7'd27; // INC
8'he7:family=7'd64; // SBC
8'he8:family=7'd28; // INX
8'he9:family=7'd64; // SBC
8'hea:family=7'd40; // NOP
8'heb:family=7'd90; // XBA
8'hec:family=7'd21; // CPX
8'hed:family=7'd64; // SBC
8'hee:family=7'd27; // INC
8'hef:family=7'd64; // SBC
8'hf0:family=7'd5; // BEQ
8'hf1:family=7'd64; // SBC
8'hf2:family=7'd64; // SBC
8'hf3:family=7'd64; // SBC
8'hf4:family=7'd42; // PEA
8'hf5:family=7'd64; // SBC
8'hf6:family=7'd27; // INC
8'hf7:family=7'd64; // SBC
8'hf8:family=7'd66; // SED
8'hf9:family=7'd64; // SBC
8'hfa:family=7'd56; // PLX
8'hfb:family=7'd91; // XCE
8'hfc:family=7'd33; // JSR
8'hfd:family=7'd64; // SBC
8'hfe:family=7'd27; // INC
8'hff:family=7'd64; // SBC
default:family=0;
endcase
end
endmodule
