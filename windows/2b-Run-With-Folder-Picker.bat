@echo off
setlocal
call "%~dp0_find_rscript.bat"
if not defined RSCRIPT goto :norscript
"%RSCRIPT%" "%~dp0..\R\run_log_checker_picker.R"
set "STATUS=%ERRORLEVEL%"
echo.
pause
exit /b %STATUS%

:norscript
echo.
echo R was not found. Install R, then run windows\1-Install-Packages.bat.
echo.
pause
exit /b 2
