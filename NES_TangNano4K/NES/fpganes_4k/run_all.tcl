# Gowin writes impl/ next to the opened project. Generate only the project
# descriptor and process settings here; RTL, IP and constraints stay in NES/.
set projectDir [file dirname [file normalize [info script]]]
set root [file dirname [file dirname $projectDir]]
set fd [open [file join $root VERSION] r]
fconfigure $fd -encoding utf-8
set version [string trim [string trimleft [read $fd] "\ufeff"]]
close $fd
if {![regexp {^V[0-9]+(\.[0-9]+){1,2}$} $version]} {
    error "Invalid NES version in $root/VERSION"
}
set outputDir [file join $root build $version]
file mkdir [file join $outputDir impl]
cd $outputDir

set project fpganes_4k.gprj
set fd [open [file join $projectDir $project] rb]
set descriptor [read $fd]
close $fd
# Rebase relative File entries from NES/fpganes_4k/ to build/<version>/.
regsub -all {(<File\s+path=")(?![A-Za-z]:|/)} $descriptor {\1../../NES/fpganes_4k/} descriptor
set fd [open $project wb]
puts -nonewline $fd $descriptor
close $fd
file copy -force [file join $projectDir impl project_process_config.json] impl/project_process_config.json

open_project $project
set_option -verilog_std sysv2017
set_option -top_module NES_TN4K
set_option -bit_security 0
run all
exit
