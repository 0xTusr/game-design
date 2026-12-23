@echo off
rem The website and browser game:  .\web build   .\web serve   .\web login   .\web deploy      (see docs\RELEASING.md)
set "GITSH=%ProgramFiles%\Git\bin\sh.exe"
if not exist "%GITSH%" set "GITSH=sh"
"%GITSH%" "%~dp0tools/web.sh" %*
