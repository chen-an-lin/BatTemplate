@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
rem ============================================================
rem  Job     : backup_folder
rem  Purpose : Back up SOURCE_DIR to DEST_DIR with robocopy
rem  Config  : config\jobs\backup_folder.ini
rem  Exit    : 0=success  1=backup failed  2=config error
rem ============================================================
call "%~dp0..\lib\init.bat" "%~f0" || exit /b 2
set "RC=0"
call "%LIB_DIR%\log.bat" INFO "===== START [%JOB_NAME%] RUN_ID=%RUN_ID% ====="

call "%LIB_DIR%\require.bat" SOURCE_DIR DEST_DIR BACKUP_MODE || (set "RC=2" & goto :END)

if not exist "%SOURCE_DIR%\" (
    call "%LIB_DIR%\log.bat" ERROR "Source folder not found: %SOURCE_DIR%"
    set "RC=1"
    goto :END
)

rem --- Build destination path and options ---------------------
set "_dest=%DEST_DIR%"
if "%DATE_SUBFOLDER%"=="1" set "_dest=%DEST_DIR%\%TODAY%"

set "_mode=/E"
if /i "%BACKUP_MODE%"=="MIRROR" set "_mode=/MIR"

set "_xf="
if defined EXCLUDE_FILES set "_xf=/XF %EXCLUDE_FILES%"
set "_xd="
if defined EXCLUDE_DIRS set "_xd=/XD %EXCLUDE_DIRS%"

set "_rclog=%LOG_DIR%\%JOB_NAME%_%RUN_ID%_robocopy.log"

call "%LIB_DIR%\log.bat" INFO "Source: %SOURCE_DIR%"
call "%LIB_DIR%\log.bat" INFO "Dest  : %_dest%  Mode: %BACKUP_MODE%"
call "%LIB_DIR%\log.bat" INFO "robocopy log: %_rclog%"

rem --- Run robocopy -------------------------------------------
robocopy "%SOURCE_DIR%" "%_dest%" %_mode% %_xf% %_xd% %ROBOCOPY_OPTS% /UNILOG:"%_rclog%" >nul
set "_rc=%ERRORLEVEL%"

rem robocopy exit codes: 0-7 = success, 8 or higher = error
if %_rc% GEQ 8 (
    call "%LIB_DIR%\log.bat" ERROR "robocopy failed with exit code %_rc%, see %_rclog%"
    set "RC=1"
    goto :END
)
call "%LIB_DIR%\log.bat" INFO "robocopy finished, exit code %_rc%"

rem --- Remove expired dated backup folders --------------------
if not "%DATE_SUBFOLDER%"=="1" goto :END
if not defined KEEP_DAYS goto :END
if "%KEEP_DAYS%"=="0" goto :END

rem Expiry is decided by the folder NAME (yyyyMMdd), not its modified
rem date: robocopy copies the source folder timestamp to the backup.
set "_cutoff="
for /f %%T in ('powershell -NoProfile -NonInteractive -Command "(Get-Date).AddDays(-%KEEP_DAYS%).ToString('yyyyMMdd')"') do set "_cutoff=%%T"
if not defined _cutoff (
    call "%LIB_DIR%\log.bat" WARN "Could not compute cutoff date, skipping cleanup"
    goto :END
)

call "%LIB_DIR%\log.bat" INFO "Removing backups older than %KEEP_DAYS% days (name before %_cutoff%)"
rem Only folders named exactly 8 digits are touched; others are left alone
for /f "delims=" %%D in ('dir /b /ad "%DEST_DIR%" 2^>nul ^| findstr /r /x "[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]"') do (
    if %%D LSS %_cutoff% (
        rd /s /q "%DEST_DIR%\%%D" 2>nul
        if exist "%DEST_DIR%\%%D\" (
            call "%LIB_DIR%\log.bat" WARN "Could not delete: %DEST_DIR%\%%D"
        ) else (
            call "%LIB_DIR%\log.bat" INFO "Deleted: %DEST_DIR%\%%D"
        )
    )
)

rem ------------------------------------------------------------
:END
call "%LIB_DIR%\log.bat" INFO "===== END [%JOB_NAME%] RC=%RC% ====="
exit /b %RC%
