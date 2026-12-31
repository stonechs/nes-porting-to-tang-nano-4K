`timescale 1ns/1ps
// Digital x8 memory fixture. Decode CA on the pins and drive a delayed,
// source-synchronous read stream. This is not a vendor timing model.
module HyperBusFixture(input ck, ckn, cs, reset_n, inout [7:0] dq, inout rwds);
  reg [7:0] mem [0:4194303];
  reg [47:0] ca;
  reg [15:0] cr0;
  reg [7:0] dout;
  reg drive, strobe, drive_strobe;
  integer n, base, k, writes=0, reads=0, cfg=0;
  integer delay_ps=4400, skew_ps=0;
  reg bad_config=0, drop_data=0, drop_second=0;
  assign dq = drive ? dout : 8'bz;
  assign rwds = drive_strobe ? strobe : 1'bz;
  always @(negedge cs) if (reset_n) begin
    n=0; ca=0; drive=0; drive_strobe=1; strobe=1;
  end
  always @(posedge cs or negedge reset_n) begin
    if (reset_n && n>0) begin
      if (n != (ca[47] ? 36 : ca[46] ? 8 : 28)) $fatal(1,"bad burst %h length %d",ca,n);
      if (!ca[47] && ca[46]) begin
        if (cr0!==16'h8f0f) $fatal(1,"CR0 %h",cr0);
        cfg=cfg+1;
      end
    end
    drive=0; drive_strobe=0; strobe=0; n=0;
  end
  always @(ck) if (reset_n && !cs) begin
    #0.01;
    if (ck!==!n[0] || ckn!==!ck) $fatal(1,"CK polarity");
    if (n<6) begin
      if (^dq===1'bx || rwds!==1) $fatal(1,"CA contention at %d",n);
      ca={ca[39:0],dq};
      if (n==5) begin
        if (ca[46]) begin
          if (ca[45:0]!==46'h200001000000) $fatal(1,"register CA %h",ca);
        end else begin
          if (!ca[45] || ca[44:34]!=0 || ca[15:3]!=0 || ca[0]) $fatal(1,"PRG CA %h",ca);
          base={ca[33:16],ca[2:1],2'b00};
          if (ca[47]) reads=reads+1; else writes=writes+1;
        end
        strobe<=#1 0;
        if (!ca[47] && !ca[46]) drive_strobe<=#1 0;
      end
    end else if (ca[46] && !ca[47]) begin
      if (rwds!==0) $fatal(1,"host drove RWDS during register write");
      cr0={cr0[7:0],dq};
    end else begin
      // Fixed latency 5: data starts at CK 12 (zero-based), i.e. edge 24.
      k=n-24;
      if (k<0) begin
        if (dq!==8'hzz) $fatal(1,"early data %h on edge %d",dq,n);
      end else if (!ca[47]) begin
        if (^dq===1'bx || ^rwds===1'bx) $fatal(1,"invalid write edge %d",n);
        if (!rwds) mem[base+k]=dq;
      end else if (!drop_data && !(drop_second && k>=2)) begin
        drive<=#((delay_ps+skew_ps)/1000.0) 1;
        strobe<=#(delay_ps/1000.0) !k[0];
        dout<=#((delay_ps+skew_ps)/1000.0) (ca[46] ?
          (k[0] ? (bad_config ? 8'h2f : cr0[7:0]) : cr0[15:8]) : mem[(base+k)&22'h3fffff]);
      end
    end
    n=n+1;
  end
endmodule
