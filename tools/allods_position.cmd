@echo off
setlocal
rem Each example uses a separate Godot user directory. Running it again
rem resets just that example to the saved decision.
if not defined APPDATA exit /b 2
if not defined LOCALAPPDATA exit /b 2
if not exist "%~dpn0.json" exit /b 2
set "fixture=%~n0"
set "edition=%fixture:~0,3%"
if not "%edition%"=="el1" if not "%edition%"=="el2" exit /b 2
set "original=%APPDATA%\Godot\app_userdata\Etherlords Duel"
set "APPDATA=%LOCALAPPDATA%\Demiurges\Allods playtest\%fixture%"
set "LOCALAPPDATA=%APPDATA%"
set "sample=%APPDATA%\Godot\app_userdata\Etherlords Duel"
if /i "%original%"=="%sample%" exit /b 2
if not exist "%sample%" mkdir "%sample%"
if not exist "%sample%" exit /b 2
for %%F in (profiles.json allods.json settings.json) do (
    if exist "%original%\%%F" copy /y "%original%\%%F" "%sample%\%%F" >nul
)
copy /y "%~dpn0.json" "%sample%\allods-duel-%edition%.json" >nul || exit /b 2
if /i "%~1"=="--prepare-only" exit /b 0
if not defined EI_REFERENCE set "EI_REFERENCE=%~dp0..\..\..\..\..\local\runtime\reference"
start "" /D "%~dp0.." "%~dp0..\Demiurges.exe" -- --profile=%edition% --allods --allods-resume
