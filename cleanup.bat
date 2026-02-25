@echo off
:: Check for Administrative privileges
>nul 2>&1 "%SYSTEMROOT%\system32\cacls.exe" "%SYSTEMROOT%\system32\config\system"
if '%errorlevel%' NEQ '0' (
    echo Requesting administrative privileges...
    goto UACPrompt
) else ( goto gotAdmin )

:UACPrompt
    echo Set UAC = CreateObject^("Shell.Application"^) > "%temp%\getadmin.vbs"
    set params = %*:"=""
    echo UAC.ShellExecute "cmd.exe", "/c %~s0 %params%", "", "runas", 1 >> "%temp%\getadmin.vbs"
    "%temp%\getadmin.vbs"
    del "%temp%\getadmin.vbs"
    exit /B

:gotAdmin
    pushd "%CD%"
    CD /D "%~dp0"

echo ============================================
echo       WINDOWS CLEANUP TOOL
echo ============================================
echo.

:: Clear User Temp
echo Cleaning User Temp (%temp%)...
del /s /f /q "%temp%\*.*" >nul 2>&1
for /d %%i in ("%temp%\*") do rd /s /q "%%i" >nul 2>&1
echo Done.
echo.

:: Clear System Temp
echo Cleaning System Temp (C:\Windows\Temp)...
del /s /f /q "C:\Windows\Temp\*.*" >nul 2>&1
for /d %%i in ("C:\Windows\Temp\*") do rd /s /q "%%i" >nul 2>&1
echo Done.
echo.

:: Clear Prefetch
echo Cleaning Prefetch (C:\Windows\Prefetch)...
del /s /f /q "C:\Windows\Prefetch\*.*" >nul 2>&1
for /d %%i in ("C:\Windows\Prefetch\*") do rd /s /q "%%i" >nul 2>&1
echo Done.
echo.

:: Clear Cookies (Standard paths)
echo Cleaning Cookies...
del /s /f /q "%userprofile%\Cookies\*.*" >nul 2>&1
del /s /f /q "%userprofile%\AppData\Roaming\Microsoft\Windows\Cookies\*.*" >nul 2>&1
echo Done.
echo.

echo ============================================
echo       CLEANUP COMPLETED SUCCESSFULLY
echo ============================================
pause
