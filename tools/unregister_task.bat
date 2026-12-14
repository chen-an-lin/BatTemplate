@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
rem ============================================================
rem  unregister_task.bat - Remove a job from Windows Task Scheduler
rem
rem  Usage (must run as Administrator):
rem    Double-click / right-click "Run as administrator"  -> menu
rem    tools\unregister_task.bat <job>
rem ============================================================
if "%~1"=="" goto :MENU

call :IS_ADMIN || (
    echo [ERROR] Administrator rights required. Right-click and choose "Run as administrator".
    exit /b 1
)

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
:MENU
call :IS_ADMIN || (
    echo [ERROR] Administrator rights required. Right-click and choose "Run as administrator".
    echo.
    pause
    exit /b 1
)
call "%~dp0list_tasks.bat" --nopause
set "_pick="
set /p "_pick=Enter job name to remove (Enter = cancel): "
if not defined _pick exit /b 0
call "%~f0" "%_pick%"
set "_rc=%ERRORLEVEL%"
echo.
pause
exit /b %_rc%

rem ------------------------------------------------------------
rem  See register_task.bat for why "net session" is not used
:IS_ADMIN
whoami /groups | findstr /c:"S-1-16-12288" /c:"S-1-16-16384" >nul
exit /b %ERRORLEVEL%
