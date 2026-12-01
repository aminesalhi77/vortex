# Windows version of sync_agent_skills.sh. Run from anywhere:
#   powershell -ExecutionPolicy Bypass -File tools\sync_agent_skills.ps1
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
New-Item -ItemType Directory -Force -Path ".claude\skills" | Out-Null
$dirs = Get-ChildItem -Directory ".agents\skills"
foreach ($d in $dirs) {
	$dest = Join-Path ".claude\skills" $d.Name
	if (Test-Path $dest) { Remove-Item -Recurse -Force $dest }
	Copy-Item -Recurse $d.FullName $dest
}
Write-Host "Synced $($dirs.Count) skills to .claude\skills\"
