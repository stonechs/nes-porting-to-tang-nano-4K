param([string]$Cc65 = 'D:\2026work\6502\third_party\cc65\bin', [switch]$Update)
$ErrorActionPreference = 'Stop'
$output = & "$PSScriptRoot/../Get-NesBuildDirectory.ps1"
New-Item -ItemType Directory -Force $output | Out-Null
& "$Cc65/ca65.exe" "$PSScriptRoot/boot.s" -o "$output/boot.o" -l "$output/boot.lst"
if ($LASTEXITCODE) {throw 'boot assembly failed'}
& "$Cc65/ld65.exe" -C "$PSScriptRoot/boot.cfg" -m "$output/boot.map" -o "$output/boot.bin" "$output/boot.o"
if ($LASTEXITCODE) {throw 'boot link failed'}
$bytes = [IO.File]::ReadAllBytes("$output/boot.bin")
if ($bytes.Length -ne 2048) {throw 'expected 2 KiB ROM'}
$lines = @(
    '// Generated from tools/flash/boot.s by build_boot.ps1 -Update.'
    'module NES4KBootRom(input wire clk, input wire [10:0] addr, output wire [7:0] data);'
    '    wire [31:0] q;'
    '    assign data = q[7:0];'
    "    SP #(.READ_MODE(1'b0), .WRITE_MODE(2'b00), .BIT_WIDTH(8),"
)
for ($i=0; $i -lt 64; $i++) {
    $word = ($bytes[($i*32+31)..($i*32)] | ForEach-Object { $_.ToString('X2') }) -join ''
    $suffix = if ($i -eq 63) {')'} else {','}
    $lines += ("        .INIT_RAM_{0:X2}(256'h{1}){2}" -f $i,$word,$suffix)
}
$lines += @(
    "    rom(.CLK(clk), .CE(1'b1), .OCE(1'b1), .RESET(1'b0), .WRE(1'b0),"
    "        .BLKSEL(3'b0), .AD({addr,3'b0}), .DI(32'b0), .DO(q));"
    'endmodule'
)
$text = ($lines -join "`n") + "`n"
$src = Join-Path $PSScriptRoot '../../NES/fpganes/src/NES4KBootRom.v'
if ($Update) { [IO.File]::WriteAllText($src,$text,[Text.Encoding]::ASCII) }
if ([IO.File]::ReadAllText($src).Replace("`r",'') -cne $text) {throw 'Boot ROM out of date. Run build_boot.ps1 -Update.'}
Write-Host "Verified $output/boot.bin against NES4KBootRom.v"
