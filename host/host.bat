@echo off
set "UTOS_NODE=%~dp0..\node\node.exe"
if not exist "%UTOS_NODE%" set "UTOS_NODE=node"
"%UTOS_NODE%" "%~dp0host.mjs"
