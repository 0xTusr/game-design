@echo off
rem Launches the game. Double-click, or run: play.bat 4   (people at this PC, 1 to 8; the menu can change it)
set GODOT=D:\tools\godot-4.7.2\bin\Godot_v4.7.2-stable_win64.exe
set PLAYERS=
if not "%1"=="" set PLAYERS=--players=%1
"%GODOT%" --path "%~dp0game" -- %PLAYERS%
