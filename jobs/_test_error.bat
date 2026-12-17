@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
rem ============================================================
rem  Job     : _test_error
rem  Purpose : Write a fake ERROR line to test alert_log
rem  Config  : none
rem  Exit    : always 1 (simulated failure)
rem
rem  Steps:
rem    1. jobs\alert_log.bat      (first time only: records positions)
rem    2. jobs\_test_error.bat    (writes a fake ERROR)
rem    3. jobs\alert_log.bat      (should report 1 new alert)
rem ============================================================
call "%~dp0..\lib\init.bat" "%~f0" || exit /b 2
set "RC=1"
call "%LIB_DIR%\log.bat" INFO "===== START [%JOB_NAME%] RUN_ID=%RUN_ID% ====="

rem The random number makes each test a "new" problem, so REPEAT_HOURS
rem does not suppress it when you run this test several times
call "%LIB_DIR%\log.bat" ERROR "This is a TEST error, please ignore (no. %RANDOM%)"

call "%LIB_DIR%\log.bat" INFO "===== END [%JOB_NAME%] RC=%RC% ====="
exit /b %RC%
