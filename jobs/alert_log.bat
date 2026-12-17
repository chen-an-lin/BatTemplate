@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
rem ============================================================
rem  Job     : alert_log
rem  Purpose : Scan only the NEW lines of log files and send a
rem            notification when a keyword (e.g. [ERROR]) appears
rem  Config  : config\jobs\alert_log.ini
rem  Exit    : 0=success  1=scan or notification failed  2=config error
rem
rem  Usage   : jobs\alert_log.bat          normal scan
rem            jobs\alert_log.bat --test   send a test notification only
rem ============================================================
call "%~dp0..\lib\init.bat" "%~f0" || exit /b 2
set "RC=0"
call "%LIB_DIR%\log.bat" INFO "===== START [%JOB_NAME%] RUN_ID=%RUN_ID% ====="

call "%LIB_DIR%\require.bat" LOG_PATHS KEYWORDS NOTIFY_METHOD STATE_FILE || (set "RC=2" & goto :END)

rem alert_log.ps1 reads its settings from the environment variables
set "_test="
if /i "%~1"=="--test" set "_test=-Test"
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%LIB_DIR%\alert_log.ps1" %_test%
set "RC=%ERRORLEVEL%"

rem ------------------------------------------------------------
:END
call "%LIB_DIR%\log.bat" INFO "===== END [%JOB_NAME%] RC=%RC% ====="
exit /b %RC%
