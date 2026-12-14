@echo off
rem ============================================================
rem  require.bat - Check that required settings are defined
rem
rem  Usage: call "%LIB_DIR%\require.bat" KEY1 KEY2 ... || (set "RC=2" & goto :END)
rem  Logs an ERROR and returns 1 if any KEY is not defined.
rem ============================================================
set "_req_missing="
:LOOP
if "%~1"=="" goto :DONE
if not defined %~1 set "_req_missing=%_req_missing% %~1"
shift
goto :LOOP

:DONE
if not defined _req_missing exit /b 0
call "%LIB_DIR%\log.bat" ERROR "Missing required setting(s):%_req_missing% (check config\jobs\%JOB_NAME%.ini)"
set "_req_missing="
exit /b 1
