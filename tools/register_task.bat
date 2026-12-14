@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
rem ============================================================
rem  register_task.bat - Register a job in Windows Task Scheduler
rem                      using the schedule settings in its ini file
rem
rem  Usage (must run as Administrator):
rem    Double-click / right-click "Run as administrator"  -> menu
rem    tools\register_task.bat <job>    e.g. tools\register_task.bat check_disk
rem    tools\register_task.bat --all    all jobs in jobs\ (except names starting with _)
rem
rem  Reads from config\jobs\<job>.ini:
rem    TASK_SCHEDULE    MINUTE / HOURLY / DAILY / WEEKLY / MONTHLY / ONSTART
rem    TASK_MODIFIER    interval (e.g. MINUTE + 5 = every 5 minutes)
rem    TASK_START_TIME  start time HH:mm
rem    TASK_DAYS        WEEKLY: MON,TUE...  MONTHLY: 1-31 (optional)
rem  and TASK_FOLDER, TASK_RUN_AS from config\global.ini
rem ============================================================
rem No argument (usually a double-click): show the menu
if "%~1"=="" goto :MENU

call :IS_ADMIN || (
    echo [ERROR] Administrator rights required. Right-click and choose "Run as administrator".
    exit /b 1
)

if /i "%~1"=="--all" goto :ALL

for %%I in ("%~dp0..\jobs\%~1.bat") do set "JOB_BAT=%%~fI"
if not exist "%JOB_BAT%" (
    echo [ERROR] Job not found: %JOB_BAT%
    exit /b 2
)

rem Reuse init.bat to load this job's config (logs go to the job's log file)
call "%~dp0..\lib\init.bat" "%JOB_BAT%" || exit /b 2

call "%LIB_DIR%\require.bat" TASK_FOLDER TASK_RUN_AS TASK_SCHEDULE || exit /b 2

set "_args=/SC %TASK_SCHEDULE%"
if defined TASK_MODIFIER   set "_args=%_args% /MO %TASK_MODIFIER%"
if defined TASK_DAYS       set "_args=%_args% /D %TASK_DAYS%"
if defined TASK_START_TIME set "_args=%_args% /ST %TASK_START_TIME%"
set "_tn=%TASK_FOLDER%\%JOB_NAME%"

call "%LIB_DIR%\log.bat" INFO "Registering task %_tn%: %_args% /RU %TASK_RUN_AS%"
schtasks /Create /F /TN "%_tn%" /TR "\"%JOB_BAT%\"" %_args% /RU "%TASK_RUN_AS%" /RL HIGHEST
if errorlevel 1 (
    call "%LIB_DIR%\log.bat" ERROR "Failed to register task: %_tn%"
    exit /b 1
)
call "%LIB_DIR%\log.bat" INFO "Task registered: %_tn%"
exit /b 0

rem ------------------------------------------------------------
:ALL
set "_allrc=0"
for %%F in ("%~dp0..\jobs\*.bat") do call :REG_ONE "%%~nF"
exit /b %_allrc%

:REG_ONE
set "_name=%~1"
if "%_name:~0,1%"=="_" exit /b 0
call "%~f0" "%_name%" || set "_allrc=1"
exit /b 0

rem ------------------------------------------------------------
rem  Interactive menu: pauses before exit so the window stays open
:MENU
call :IS_ADMIN || (
    echo [ERROR] Administrator rights required. Right-click and choose "Run as administrator".
    echo.
    pause
    exit /b 1
)
echo ============================================
echo  Register job in Task Scheduler
echo ============================================
echo Available jobs:
for %%F in ("%~dp0..\jobs\*.bat") do call :SHOW_JOB "%%~nF"
echo.
set "_pick="
set /p "_pick=Enter job name (all = register all, Enter = cancel): "
if not defined _pick exit /b 0
if /i "%_pick%"=="all" (
    call "%~f0" --all
) else (
    call "%~f0" "%_pick%"
)
set "_rc=%ERRORLEVEL%"
echo.
if "%_rc%"=="0" (
    echo Done. Open Task Scheduler AS ADMINISTRATOR and look in the BatTemplate folder,
    echo or run tools\list_tasks.bat
) else (
    echo FAILED ^(exit code %_rc%^). See the messages above.
)
echo.
pause
exit /b %_rc%

:SHOW_JOB
set "_name=%~1"
if "%_name:~0,1%"=="_" exit /b 0
echo    %_name%
exit /b 0

rem ------------------------------------------------------------
rem  Returns 0 if running elevated (Administrator), 1 otherwise.
rem  Checks the integrity level SID: S-1-16-12288 = High, S-1-16-16384 = System.
rem  "net session" is NOT used: it depends on the Server service and
rem  gives a false result when that service is disabled.
:IS_ADMIN
whoami /groups | findstr /c:"S-1-16-12288" /c:"S-1-16-16384" >nul
exit /b %ERRORLEVEL%
