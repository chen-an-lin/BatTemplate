@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
rem ============================================================
rem  Job     : _template  (copy and rename this file to make a new job)
rem  Purpose : describe what this job does
rem  Config  : config\jobs\<same name as this bat>.ini
rem  Exit    : 0=success  1=failed  2=config error
rem
rem  To create a new job:
rem    1. Copy this file to jobs\my_job.bat
rem    2. Create config\jobs\my_job.ini with the settings you need
rem    3. List required settings in the "require" line below
rem    4. Write the logic in the MAIN section, read values with %KEY%
rem
rem  IMPORTANT: keep .bat files ASCII only (no Chinese).
rem  cmd.exe can mis-parse UTF-8 multibyte text inside batch files.
rem  Chinese is fine in .ini files and README.
rem ============================================================
call "%~dp0..\lib\init.bat" "%~f0" || exit /b 2
set "RC=0"
call "%LIB_DIR%\log.bat" INFO "===== START [%JOB_NAME%] RUN_ID=%RUN_ID% ====="

rem --- Required settings ---------------------------------------
call "%LIB_DIR%\require.bat" EXAMPLE_KEY || (set "RC=2" & goto :END)

rem --- MAIN ----------------------------------------------------
call "%LIB_DIR%\log.bat" INFO "EXAMPLE_KEY=%EXAMPLE_KEY%"

rem Save ERRORLEVEL before calling log.bat:
rem   some_command.exe
rem   set "_rc=%ERRORLEVEL%"
rem   if not "%_rc%"=="0" (
rem       call "%LIB_DIR%\log.bat" ERROR "some_command failed, exit code %_rc%"
rem       set "RC=1"
rem       goto :END
rem   )

rem --- END -----------------------------------------------------
:END
call "%LIB_DIR%\log.bat" INFO "===== END [%JOB_NAME%] RC=%RC% ====="
exit /b %RC%
