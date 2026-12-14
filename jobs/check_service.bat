@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
rem ============================================================
rem  Job     : check_service
rem  Purpose : Check Windows services are running, optionally start them
rem  Config  : config\jobs\check_service.ini
rem  Exit    : 0=all OK (incl. restarted)  1=a service is down  2=config error
rem ============================================================
call "%~dp0..\lib\init.bat" "%~f0" || exit /b 2
set "RC=0"
call "%LIB_DIR%\log.bat" INFO "===== START [%JOB_NAME%] RUN_ID=%RUN_ID% ====="

call "%LIB_DIR%\require.bat" SERVICES || (set "RC=2" & goto :END)
if not defined START_WAIT_SECONDS set "START_WAIT_SECONDS=10"

for %%S in ("%SERVICES:;=" "%") do call :CHECK_SERVICE "%%~S"
goto :END

rem ------------------------------------------------------------
:CHECK_SERVICE
set "_svc=%~1"
if "%_svc%"=="" exit /b 0

sc query "%_svc%" >nul 2>&1
if errorlevel 1 (
    call "%LIB_DIR%\log.bat" ERROR "Service not found: %_svc%"
    set "RC=1"
    exit /b 0
)

call :IS_RUNNING "%_svc%"
if not errorlevel 1 (
    call "%LIB_DIR%\log.bat" INFO "Service running: %_svc%"
    exit /b 0
)

if not "%AUTO_START%"=="1" (
    call "%LIB_DIR%\log.bat" ERROR "Service not running: %_svc% (AUTO_START disabled)"
    set "RC=1"
    exit /b 0
)

call "%LIB_DIR%\log.bat" WARN "Service not running: %_svc%, trying to start..."
sc start "%_svc%" >nul 2>&1
call "%LIB_DIR%\sleep.bat" %START_WAIT_SECONDS%

call :IS_RUNNING "%_svc%"
if not errorlevel 1 (
    call "%LIB_DIR%\log.bat" WARN "Service restarted: %_svc%"
) else (
    call "%LIB_DIR%\log.bat" ERROR "Service failed to start: %_svc%"
    set "RC=1"
)
exit /b 0

rem ------------------------------------------------------------
rem  Returns 0 if RUNNING, 1 otherwise
:IS_RUNNING
sc query "%~1" | find /i "RUNNING" >nul
exit /b %ERRORLEVEL%

rem ------------------------------------------------------------
:END
call "%LIB_DIR%\log.bat" INFO "===== END [%JOB_NAME%] RC=%RC% ====="
exit /b %RC%
