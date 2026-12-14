@echo off
rem ============================================================
rem  load_config.bat - Load a KEY=VALUE config file into env vars
rem
rem  Usage: call "%LIB_DIR%\load_config.bat" "file.ini" [required]
rem    required : return 1 if the file does not exist
rem               (otherwise a missing file is silently skipped)
rem
rem  File format:
rem    - One KEY=VALUE per line, no spaces around "=", no quotes
rem    - Lines starting with # or ; are comments, [section] is ignored
rem    - Values may reference earlier vars, e.g. LOG_DIR=%BASE_DIR%\logs
rem    - A literal percent sign in a value must be written as 4 of them
rem ============================================================
if not exist "%~1" (
    if /i "%~2"=="required" (
        echo [ERROR] Config file not found: %~1
        exit /b 1
    )
    exit /b 0
)

for /f "usebackq eol=# tokens=1,* delims==" %%A in ("%~1") do (
    call :SETVAR "%%A" "%%B"
)
set "_cfg_key="
exit /b 0

:SETVAR
set "_cfg_key=%~1"
if "%_cfg_key:~0,1%"==";" exit /b 0
if "%_cfg_key:~0,1%"=="[" exit /b 0
call set "%_cfg_key%=%~2"
exit /b 0
