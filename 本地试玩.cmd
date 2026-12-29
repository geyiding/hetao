@echo off
setlocal
cd /d "%~dp0"
set PYTHONUTF8=1
for /d %%D in ("%USERPROFILE%\.taptap-maker\python\uv\cpython-3.12*-windows-x86_64-none") do if exist "%%~fD\python.exe" set "MAKER_PY=%%~fD\python.exe"
if not defined MAKER_PY (
  echo This PC needs TapTap Maker local preview tools.
  pause
  exit /b 1
)
if /i "%~1"=="--check" (
  "%MAKER_PY%" "devtools\play.py" --check
) else (
  "%MAKER_PY%" "devtools\play.py"
)
if errorlevel 1 (
  if /i not "%~1"=="--check" pause
  exit /b 1
)
