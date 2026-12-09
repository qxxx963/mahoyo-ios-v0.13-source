@echo off
chcp 65001 >nul
cd /d "%~dp0"
where py >nul 2>&1
if not errorlevel 1 (
  py -3 -X utf8 ios\desktop\prepare_wizard.py
) else (
  python -X utf8 ios\desktop\prepare_wizard.py
)
if errorlevel 1 echo Preparation did not finish. Check the error above.
pause
