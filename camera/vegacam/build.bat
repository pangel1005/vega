@echo off
rem Compila VegaCam.dll y vegacam.exe con las Build Tools de Visual Studio (C++ y SDK de Windows 11).
setlocal
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
for /f "usebackq delims=" %%i in (`call "%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VS=%%i"
if not defined VS (
  echo No encuentro las Build Tools de C++.
  exit /b 1
)
call "%VS%\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
cd /d "%~dp0"
if not exist out mkdir out
set FLAGS=/nologo /std:c++17 /O2 /W4 /EHsc /MT /utf-8 /DUNICODE /D_UNICODE
cl %FLAGS% /LD source.cpp /Fe:out\VegaCam.dll /Fo:out\ /link /DEF:vegacam.def mfplat.lib mfuuid.lib ole32.lib advapi32.lib propsys.lib || exit /b 1
cl %FLAGS% vegacam.cpp /Fe:out\vegacam.exe /Fo:out\ /link mfplat.lib mfsensorgroup.lib mfuuid.lib ole32.lib || exit /b 1
echo Compilado en %~dp0out
