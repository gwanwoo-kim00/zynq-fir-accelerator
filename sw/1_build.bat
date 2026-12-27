@echo off
cd /d "%~dp0"
set VITIS=C:\Xilinx\Vitis\2024.2\bin\vitis.bat
if not exist "%VITIS%" (
    echo STOP: %VITIS% not found.
    pause
    exit /b 1
)
set "FIR_KIT=%~dp0"
call "%VITIS%" -s "%~dp0build_vitis.py"
pause
