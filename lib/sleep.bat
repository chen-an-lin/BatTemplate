@echo off
rem ============================================================
rem  sleep.bat - Wait N seconds
rem
rem  Usage: call "%LIB_DIR%\sleep.bat" N
rem
rem  Uses ping instead of "timeout": timeout fails when run by
rem  Task Scheduler because there is no console input.
rem ============================================================
set /a "_sleep_n=%~1 + 1" 2>nul
if %_sleep_n% LEQ 1 exit /b 0
ping -n %_sleep_n% 127.0.0.1 >nul
set "_sleep_n="
exit /b 0
