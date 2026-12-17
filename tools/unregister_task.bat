@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
rem ============================================================
rem  unregister_task.bat - Remove a job from Windows Task Scheduler
rem
rem  Usage (must run as Administrator):
rem    Double-click / right-click "Run as administrator"  -> menu
rem    tools\unregister_task.bat <job>
rem    tools\unregister_task.bat --all    all jobs in jobs\ that are registered
rem                                       (no confirmation, for scripts)
rem ============================================================
if "%~1"=="" goto :MENU

call :IS_ADMIN || (
    echo [ERROR] Administrator rights required. Right-click and choose "Run as administrator".
    exit /b 1
)

if /i "%~1"=="--all" goto :ALL

call "%~dp0..\lib\init.bat" "%~dp0..\jobs\%~1.bat" || exit /b 2
set "_tn=%TASK_FOLDER%\%JOB_NAME%"

schtasks /Delete /F /TN "%_tn%"
if errorlevel 1 (
    call "%LIB_DIR%\log.bat" ERROR "Failed to remove task: %_tn%"
    exit /b 1
)
call "%LIB_DIR%\log.bat" INFO "Task removed: %_tn%"
exit /b 0

rem ------------------------------------------------------------
rem  Only removes tasks that match a bat file in jobs\; other tasks in
rem  the same Task Scheduler folder are left alone
:ALL
call "%~dp0..\lib\init.bat" "%~f0" || exit /b 2
call "%LIB_DIR%\require.bat" TASK_FOLDER || exit /b 2
set "_allrc=0"
set "_found=0"
for %%F in ("%~dp0..\jobs\*.bat") do call :REMOVE_ONE "%%~nF"
if "%_found%"=="0" echo No registered jobs found in Task Scheduler folder: %TASK_FOLDER%
exit /b %_allrc%

:REMOVE_ONE
schtasks /Query /TN "%TASK_FOLDER%\%~1" >nul 2>&1
if errorlevel 1 exit /b 0
set "_found=1"
call "%~f0" "%~1" || set "_allrc=1"
exit /b 0

rem ------------------------------------------------------------
:MENU
call :IS_ADMIN || (
    echo [ERROR] Administrator rights required. Right-click and choose "Run as administrator".
    echo.
    pause
    exit /b 1
)
call "%~dp0list_tasks.bat" --nopause
set "_pick="
set /p "_pick=Enter job name to remove (all = remove all, Enter = cancel): "
if not defined _pick exit /b 0
if /i "%_pick%"=="all" goto :CONFIRM_ALL
call "%~f0" "%_pick%"
goto :MENU_END

:CONFIRM_ALL
set "_yes="
set /p "_yes=Remove ALL jobs of this project from Task Scheduler? (Y = yes, anything else = cancel): "
if /i not "%_yes%"=="Y" (
    echo Cancelled, nothing was removed.
    echo.
    pause
    exit /b 0
)
call "%~f0" --all

:MENU_END
set "_rc=%ERRORLEVEL%"
echo.
pause
exit /b %_rc%

rem ------------------------------------------------------------
rem  See register_task.bat for why "net session" is not used
:IS_ADMIN
whoami /groups | findstr /c:"S-1-16-12288" /c:"S-1-16-16384" >nul
exit /b %ERRORLEVEL%
