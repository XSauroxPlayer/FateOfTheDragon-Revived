@echo off
rem Builds ddraw.dll and the launcher TreRegni.exe (Visual Studio 2022 with C++ and its CMake) and copies them into game\.
setlocal
set CMAKE=cmake
where cmake >nul 2>nul || set CMAKE="C:\Program Files\Microsoft Visual Studio\2022\Community\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe"
%CMAKE% -S "%~dp0wrapper" -B "%~dp0wrapper\build" -A Win32 || exit /b 1
%CMAKE% --build "%~dp0wrapper\build" --config Release -- /m /v:minimal || exit /b 1
if exist "%~dp0game\sanguo.exe" (
    copy /y "%~dp0wrapper\build\ddraw\Release\ddraw.dll" "%~dp0game\" >nul
    copy /y "%~dp0wrapper\build\launcher\Release\TreRegni.exe" "%~dp0game\" >nul
    if not exist "%~dp0game\TreRegni.ini" copy "%~dp0wrapper\TreRegni.ini" "%~dp0game\" >nul
    echo Copied ddraw.dll and TreRegni.exe into game\
)
