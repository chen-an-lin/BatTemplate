@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
rem ============================================================
rem  Job     : cleanup_files
rem  Purpose : Delete files older than KEEP_DAYS in the target folders
rem  Config  : config\jobs\cleanup_files.ini
rem  Exit    : 0=success  1=some files/folders failed  2=config error
rem ============================================================
call "%~dp0..\lib\init.bat" "%~f0" || exit /b 2
set "RC=0"
call "%LIB_DIR%\log.bat" INFO "===== START [%JOB_NAME%] RUN_ID=%RUN_ID% ====="

call "%LIB_DIR%\require.bat" TARGET_DIRS FILE_PATTERN KEEP_DAYS || (set "RC=2" & goto :END)

set "_subdir="
if "%RECURSIVE%"=="1" set "_subdir=/S"
if "%DRY_RUN%"=="1" call "%LIB_DIR%\log.bat" WARN "DRY_RUN: files are only listed, not deleted"

for %%D in ("%TARGET_DIRS:;=" "%") do call :CLEAN_DIR "%%~D"
goto :END

rem ------------------------------------------------------------
:CLEAN_DIR
if "%~1"=="" exit /b 0
if not exist "%~1\" (
    call "%LIB_DIR%\log.bat" ERROR "Folder not found: %~1"
    set "RC=1"
    exit /b 0
)
call "%LIB_DIR%\log.bat" INFO "Cleaning %~1\%FILE_PATTERN% (keep %KEEP_DAYS% days)"
set "_count=0"
set "_fail=0"
rem forfiles prints an error when nothing matches; that is normal, so hide it
for /f "delims=" %%F in ('forfiles /P "%~1" /M "%FILE_PATTERN%" %_subdir% /D -%KEEP_DAYS% /C "cmd /c if @isdir==FALSE echo @path" 2^>nul') do (
    if "%DRY_RUN%"=="1" (
        >>"%LOG_FILE%" echo(    [DRY_RUN] %%~F
        set /a _count+=1
    ) else (
        del /f /q "%%~F" 2>nul
        if exist "%%~F" (
            >>"%LOG_FILE%" echo(    [FAIL] %%~F
            set /a _fail+=1
        ) else (
            >>"%LOG_FILE%" echo(    [DEL]  %%~F
            set /a _count+=1
        )
    )
)
call "%LIB_DIR%\log.bat" INFO "Done: %_count% deleted/listed, %_fail% failed"
if not "%_fail%"=="0" (
    call "%LIB_DIR%\log.bat" ERROR "%_fail% file(s) in %~1 could not be deleted (in use or access denied)"
    set "RC=1"
)
exit /b 0

rem ------------------------------------------------------------
:END
call "%LIB_DIR%\log.bat" INFO "===== END [%JOB_NAME%] RC=%RC% ====="
exit /b %RC%
