@echo off
setlocal
call "%~dp0_find_rscript.bat"
if not defined RSCRIPT goto :norscript
"%RSCRIPT%" "%~dp0..\R\install_packages.R"
set "STATUS=%ERRORLEVEL%"
echo.
pause
exit /b %STATUS%

:norscript
echo.
echo R was not found.
echo Install R from https://cran.r-project.org/bin/windows/base/ and run this again.
echo.
pause
exit /b 2
