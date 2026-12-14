@echo off
rem ============================================================
rem  log.bat - Write a log line to the console and LOG_FILE
rem
rem  Usage: call "%LIB_DIR%\log.bat" LEVEL "message"
rem    LEVEL: INFO / WARN / ERROR
rem
rem  Related settings (global.ini):
rem    LOG_TO_CONSOLE=1     also print to the console
rem    EVENTLOG_ENABLED=1   also write ERROR lines to Windows Event Log
rem
rem  NOTE: ERRORLEVEL is reset to 0 when this returns.
rem        Save a command's ERRORLEVEL to a variable before logging.
rem ============================================================
setlocal EnableExtensions DisableDelayedExpansion
set "_t=%time: =0%"
set "_line=[%date% %_t:~0,8%] [%~1] %~2"
setlocal EnableDelayedExpansion
if not "!LOG_TO_CONSOLE!"=="0" echo(!_line!
if defined LOG_FILE >>"!LOG_FILE!" echo(!_line!
endlocal

if /i "%~1"=="ERROR" if "%EVENTLOG_ENABLED%"=="1" (
    eventcreate /T ERROR /ID %EVENTLOG_ID% /L APPLICATION /SO "%EVENTLOG_SOURCE%" /D "[%JOB_NAME%] %~2" >nul 2>&1
)
endlocal
exit /b 0
