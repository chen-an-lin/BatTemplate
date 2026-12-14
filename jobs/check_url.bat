@echo off
chcp 65001 >nul
setlocal EnableExtensions DisableDelayedExpansion
rem ============================================================
rem  Job     : check_url
rem  Purpose : Check HTTP status codes of websites / APIs
rem  Config  : config\jobs\check_url.ini
rem  Exit    : 0=all OK  1=a URL failed  2=config error
rem ============================================================
call "%~dp0..\lib\init.bat" "%~f0" || exit /b 2
set "RC=0"
call "%LIB_DIR%\log.bat" INFO "===== START [%JOB_NAME%] RUN_ID=%RUN_ID% ====="

call "%LIB_DIR%\require.bat" URLS EXPECT_STATUS || (set "RC=2" & goto :END)
if not defined TIMEOUT_SECONDS set "TIMEOUT_SECONDS=10"
if not defined RETRY set "RETRY=0"
set "_insecure="
if "%INSECURE%"=="1" set "_insecure=-k"

where curl.exe >nul 2>&1 || (
    call "%LIB_DIR%\log.bat" ERROR "curl.exe not found (built in since Windows 10 1803)"
    set "RC=1"
    goto :END
)

rem URLs may contain ? or *, which a plain "for" treats as wildcards,
rem so the list is split one item at a time with "for /f"
set "_list=%URLS%"
:NEXT_URL
if not defined _list goto :END
set "_cur=%_list%"
set "_list="
for /f "tokens=1* delims=;" %%A in ("%_cur%") do (
    set "_list=%%B"
    call :CHECK_URL "%%A"
)
goto :NEXT_URL

rem ------------------------------------------------------------
:CHECK_URL
set "_url=%~1"
set /a "_tries=RETRY + 1"
set "_n=0"
:TRY
set /a _n+=1
set "_code=000"
for /f %%C in ('curl.exe -s -o nul -w "%%{http_code}" --max-time %TIMEOUT_SECONDS% %_insecure% "%_url%" 2^>nul') do set "_code=%%C"

for %%E in (%EXPECT_STATUS%) do if "%_code%"=="%%E" (
    call "%LIB_DIR%\log.bat" INFO "OK [%_code%] %_url%"
    exit /b 0
)
if %_n% LSS %_tries% (
    call "%LIB_DIR%\log.bat" WARN "Attempt %_n% failed [%_code%] %_url%, retrying in 5 seconds"
    call "%LIB_DIR%\sleep.bat" 5
    goto :TRY
)
call "%LIB_DIR%\log.bat" ERROR "FAILED [%_code%] %_url% (expected: %EXPECT_STATUS%; 000 = connection failed or timed out)"
set "RC=1"
exit /b 0

rem ------------------------------------------------------------
:END
call "%LIB_DIR%\log.bat" INFO "===== END [%JOB_NAME%] RC=%RC% ====="
exit /b %RC%
