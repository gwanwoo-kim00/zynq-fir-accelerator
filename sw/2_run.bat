@echo off
cd /d "%~dp0"
if not exist "%~dp0out\fir_app.elf" (
    echo STOP: run 1_build.bat first.
    pause
    exit /b 1
)
set XSDB=C:\Xilinx\Vitis\2024.2\bin\xsdb.bat
if not exist "%XSDB%" set XSDB=C:\Xilinx\Vivado\2024.2\bin\xsdb.bat
if not exist "%XSDB%" (
    echo STOP: xsdb.bat not found.
    pause
    exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_board.ps1" -Xsdb "%XSDB%"
pause
