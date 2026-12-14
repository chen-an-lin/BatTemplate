@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
rem ============================================================
rem  list_tasks.bat - List this project's scheduled tasks with
rem                   last run time and last result
rem
rem  Usage (must run as Administrator, otherwise tasks running as
rem  SYSTEM are hidden):
rem    tools\list_tasks.bat              pauses before exit
rem    tools\list_tasks.bat --nopause
rem
rem  LastResult: 0 = success, otherwise the job's exit code
rem              (1 = failed, 2 = config error)
rem              "Never run" = Windows code 267011 (0x41303)
rem              "Running"   = Windows code 267009 (0x41301)
rem ============================================================
whoami /groups | findstr /c:"S-1-16-12288" /c:"S-1-16-16384" >nul || (
    echo [WARN] Not running as Administrator: tasks running as SYSTEM will not be shown.
    echo.
)
call "%~dp0..\lib\init.bat" "%~f0" || exit /b 2
powershell -NoProfile -NonInteractive -Command ^
  "$t = Get-ScheduledTask -TaskPath '\%TASK_FOLDER%\' -ErrorAction SilentlyContinue;" ^
  "if (-not $t) { Write-Host 'No tasks found in Task Scheduler folder: %TASK_FOLDER%'; exit 0 }" ^
  "$fmt = 'yyyy/MM/dd HH:mm:ss';" ^
  "$t | ForEach-Object { $i = $_ | Get-ScheduledTaskInfo; $r = $i.LastTaskResult;" ^
  "  $never = ($r -eq 267011);" ^
  "  if ($never) { $res = 'Never run' } elseif ($r -eq 267009) { $res = 'Running' } else { $res = $r };" ^
  "  [pscustomobject]@{ Job=$_.TaskName; State=$_.State;" ^
  "    LastRun=$(if ($never -or -not $i.LastRunTime) { '-' } else { $i.LastRunTime.ToString($fmt) });" ^
  "    LastResult=$res;" ^
  "    NextRun=$(if ($i.NextRunTime) { $i.NextRunTime.ToString($fmt) } else { '-' }) } }" ^
  "| Format-Table -AutoSize"
if /i not "%~1"=="--nopause" pause
exit /b 0
