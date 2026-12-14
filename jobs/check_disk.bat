@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
rem ============================================================
rem  Job     : check_disk
rem  Purpose : Check free disk space percentage
rem  Config  : config\jobs\check_disk.ini
rem  Exit    : 0=OK (or WARN only)  1=below minimum / drive unreadable
rem            2=config error
rem ============================================================
call "%~dp0..\lib\init.bat" "%~f0" || exit /b 2
set "RC=0"
call "%LIB_DIR%\log.bat" INFO "===== START [%JOB_NAME%] RUN_ID=%RUN_ID% ====="

call "%LIB_DIR%\require.bat" DRIVES MIN_FREE_PERCENT || (set "RC=2" & goto :END)
if not defined WARN_FREE_PERCENT set "WARN_FREE_PERCENT=%MIN_FREE_PERCENT%"

for %%D in ("%DRIVES:;=" "%") do call :CHECK_DRIVE "%%~D"
goto :END

rem ------------------------------------------------------------
:CHECK_DRIVE
set "_drv=%~1"
if "%_drv%"=="" exit /b 0
set "_drv=%_drv:~0,1%"
set "_pct="
rem cmd cannot do math above 2 GB, so PowerShell does the calculation
for /f "tokens=1-3" %%a in ('powershell -NoProfile -NonInteractive -Command "$d=[IO.DriveInfo]'%_drv%'; if($d.IsReady){'{0} {1} {2}' -f [math]::Floor($d.AvailableFreeSpace*100/$d.TotalSize),[math]::Round($d.AvailableFreeSpace/1GB,1),[math]::Round($d.TotalSize/1GB,1)}" 2^>nul') do (
    set "_pct=%%a"
    set "_free=%%b"
    set "_total=%%c"
)
if not defined _pct (
    call "%LIB_DIR%\log.bat" ERROR "Drive %_drv%: not found or not ready"
    set "RC=1"
    exit /b 0
)

rem The message is expanded again by "call", so a percent sign is written as 4
set "_msg=Drive %_drv%: free %_pct%%%%% (%_free% GB / %_total% GB)"
if %_pct% LSS %MIN_FREE_PERCENT% (
    call "%LIB_DIR%\log.bat" ERROR "%_msg% below minimum %MIN_FREE_PERCENT%%%%%"
    set "RC=1"
) else if %_pct% LSS %WARN_FREE_PERCENT% (
    call "%LIB_DIR%\log.bat" WARN "%_msg% below warning level %WARN_FREE_PERCENT%%%%%"
) else (
    call "%LIB_DIR%\log.bat" INFO "%_msg%"
)
exit /b 0

rem ------------------------------------------------------------
:END
call "%LIB_DIR%\log.bat" INFO "===== END [%JOB_NAME%] RC=%RC% ====="
exit /b %RC%
