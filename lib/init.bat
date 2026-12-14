@echo off
rem ============================================================
rem  init.bat - Called at the start of every job: set up the
rem             environment and load config files
rem
rem  Usage (inside a job): call "%~dp0..\lib\init.bat" "%~f0" || exit /b 2
rem
rem  Load order (later files override earlier ones):
rem    1. config\global.ini               global settings (required)
rem    2. config\global.local.ini         per-machine override (optional)
rem    3. config\jobs\<job>.ini           job settings (optional)
rem    4. config\jobs\<job>.local.ini     per-machine override (optional)
rem
rem  Variables available afterwards:
rem    BASE_DIR  project root          LIB_DIR   lib folder
rem    CONF_DIR  config folder         JOB_NAME  job name (bat file name)
rem    RUN_ID    yyyyMMdd_HHmmss       TODAY     yyyyMMdd
rem    LOG_FILE  full path of today's log file
rem ============================================================
for %%I in ("%~dp0..") do set "BASE_DIR=%%~fI"
set "LIB_DIR=%BASE_DIR%\lib"
set "CONF_DIR=%BASE_DIR%\config"
set "JOB_NAME=%~n1"

rem Locale-independent timestamp
set "RUN_ID="
for /f %%T in ('powershell -NoProfile -NonInteractive -Command "Get-Date -Format yyyyMMdd_HHmmss"') do set "RUN_ID=%%T"
if not defined RUN_ID set "RUN_ID=00000000_000000"
set "TODAY=%RUN_ID:~0,8%"

call "%LIB_DIR%\load_config.bat" "%CONF_DIR%\global.ini" required || exit /b 1
call "%LIB_DIR%\load_config.bat" "%CONF_DIR%\global.local.ini"
call "%LIB_DIR%\load_config.bat" "%CONF_DIR%\jobs\%JOB_NAME%.ini"
call "%LIB_DIR%\load_config.bat" "%CONF_DIR%\jobs\%JOB_NAME%.local.ini"

if not defined LOG_DIR set "LOG_DIR=%BASE_DIR%\logs"
if not exist "%LOG_DIR%" mkdir "%LOG_DIR%" 2>nul
set "LOG_FILE=%LOG_DIR%\%JOB_NAME%_%TODAY%.log"
exit /b 0
