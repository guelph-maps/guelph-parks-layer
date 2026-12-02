$taskName   = "kk-GuelphParksLayer"
$projectDir = $PSScriptRoot
$logFile    = "$projectDir\logs\scheduler.log"

if (-not (Test-Path "$projectDir\logs")) {
    New-Item -ItemType Directory -Path "$projectDir\logs" | Out-Null
}

$action = New-ScheduledTaskAction `
    -Execute "cmd.exe" `
    -Argument "/c `"`"$projectDir\run-scheduled.cmd`" >> `"$logFile`" 2>&1`""

# Daily, though 126 park polygons change rarely: what moves is the gap page,
# which diffs against live OSM, and mappers want it fresh the morning after an
# evening's edits. A day with no City change costs nothing extra -- the download
# keeps the existing dated file when the features hash the same, and history
# replaces a same-day row rather than adding one.
#
# 07:00: the siblings each hold a weekly 16:30 or 10:00 slot (buildings, bus
# stops, hydrants, sidewalks, trees; water, gardens, poster columns, bike) so no
# two drive tippecanoe in the same WSL instance at once. A daily run at either
# hour would land on all of them. From 07:00 its retries end by about 08:05,
# before toronto-parks at 08:15. It ran at 21:15 until 2026-12-02 and moved so the
# evenings stay quiet; sidewalks held that daily slot from 2026-11-17 to 11-27.
# The live task's action is wrapped by task-beholder's taskrun.exe. Re-running
# this script drops the wrap (re-apply with task-beholder's wrap-tasks.ps1); to
# change only the time, use Set-ScheduledTask -Trigger.
$trigger  = New-ScheduledTaskTrigger -Daily -At "07:00"
# StartBoundary without an offset: -At alone pins today's UTC offset, and the
# task then runs an hour off its time for half the year.
$trigger.StartBoundary = (Get-Date "07:00").ToString("yyyy-MM-ddTHH:mm:ss")
# Retries live in run-scheduled.cmd, not here: 'update' exits 75 when it sees no
# usable link, and 70 when no Overpass mirror answered and the gap page fell back
# to cached OSM (published first). The wrapper tries either again up to twice, half
# an hour apart, and the 3-hour limit leaves room for that. RestartCount covers only
# a launch that fails; Task Scheduler never re-runs on an exit code.
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Hours 3) -StartWhenAvailable `
    -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 30)

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -Force

Write-Host "Scheduled '$taskName' to run daily at 07:00."
Write-Host "Log: $logFile"
