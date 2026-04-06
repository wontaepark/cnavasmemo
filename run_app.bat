@echo off
setlocal
pushd "%~dp0"

echo ===========================================
echo   CanvasMemo Standard Launch (Web)
echo ===========================================

cd /d "%~dp0canvas_memo"

if not exist pubspec.yaml (
    echo [!ERROR!] Project directory NOT found.
    pause
    exit /b
)

echo [STEP 1] Checking Flutter availability...
call flutter --version

echo [STEP 2] Running App on Chrome (Standard Mode)...
echo (We have removed all custom flags to ensure 100%% stability.)
call flutter run -d chrome

echo [FINISH] App instance closed.
pause
endlocal
popd
