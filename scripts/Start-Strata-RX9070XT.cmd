@echo off
setlocal EnableExtensions

title Qwen4-35B-A3B Launcher - RX 9070 XT

:: Customize these paths for your machine
set "STRATA_HOME=D:\Strata"
set "STRATA_DATA_DIR=%STRATA_HOME%"
set "STRATA_COMPONENTS_DIR=%STRATA_HOME%\components"
set "STRATA_INSTALL_DIR=%STRATA_HOME%\install"
set "STRATA_MODELS_DIR=%STRATA_HOME%\models"
set "STRATA_SOURCE=modelscope"
set "STRATA_PORT=2500"

:: RX 9070 XT stability & performance environment flags
set "STRATA_ATTN_LANECELL=0"
set "STRATA_PREFILL_CPU_SHARE=0"
set "STRATA_PREFILL_WARM=0"
set "STRATA_HIP_WMMA=1"
set "STRATA_HIPBLASLT_TABLE=on"

set "ROCM_BIN=%STRATA_COMPONENTS_DIR%\shapes\q4_lite\engine\0.1.75.1-windows-x86_64-hip-rx9070\rocm\bin"
set "STRATA_BIN=%STRATA_HOME%\terminal\current\bin"
set "PATH=%ROCM_BIN%;%STRATA_BIN%;%PATH%"
set "STRATA_CMD=%STRATA_BIN%\strata.cmd"

:menu
cls
echo ============================================================
echo        Qwen4-35B-A3B Launcher (RX 9070 XT 16GB / Strata)
echo ============================================================
echo.
echo   [1] 512K Coding / Long Context (k8v4 KV, prefill=2048, ARENA_PIN_GIB=7)
echo   [2] 256K Balanced / Tuned      (int8 KV, prefill=3072)
echo   [3] 128K Fast / Low-RAM        (int8 KV)
echo   [4] 256K + CPU Vision          (downloads ~0.9GB mmproj on first run)
echo.
echo   [5] Show Strata server status
echo   [6] Stop running Strata server
echo   [0] Exit
echo.
echo   API: http://127.0.0.1:%STRATA_PORT%/v1   Web UI: http://127.0.0.1:%STRATA_PORT%/
echo ============================================================
set "choice="
set /p "choice=Select an option and press Enter: "

if "%choice%"=="1" goto qwen4_512k
if "%choice%"=="2" goto qwen4_256k
if "%choice%"=="3" goto qwen4_128k
if "%choice%"=="4" goto qwen4_256k_vision
if "%choice%"=="5" goto strata_status
if "%choice%"=="6" goto strata_stop
if "%choice%"=="0" goto end

echo.
echo Invalid option "%choice%", please try again.
timeout /t 2 >nul
goto menu

:qwen4_512k
echo.
echo Starting Qwen4-35B-A3B (512K Coding / Long Context)...
set "STRATA_ARENA_PIN_GIB=7"
call "%STRATA_CMD%" launch --model ud-iq3_xxs --family qwen4-35b-a3b --data-dir "%STRATA_MODELS_DIR%" --context 512k --kv k8v4 --vision off --mtp on --tune skip --access local --port %STRATA_PORT% --set prefill=2048 --set kv-resident=20480 --set pcie-frac=0.20 --set conversation-cache-mib=256 --set vram-reserve-mib=1280 --set STRATA_ATTN_LANECELL=0 --set STRATA_PREFILL_CPU_SHARE=0 --set STRATA_PREFILL_WARM=0 --set STRATA_HIP_WMMA=1 --set STRATA_HIPBLASLT_TABLE=on --set STRATA_ARENA_PIN_GIB=7 --save-preset "Qwen4-IQ3_XXS-512K" --restart --yes
pause
goto menu

:qwen4_256k
echo.
echo Starting Qwen4-35B-A3B (256K Balanced / Tuned)...
set "STRATA_ARENA_PIN_GIB="
call "%STRATA_CMD%" launch --model ud-iq3_xxs --family qwen4-35b-a3b --data-dir "%STRATA_MODELS_DIR%" --context 256k --kv int8 --vision off --mtp on --tune skip --access local --port %STRATA_PORT% --set prefill=3072 --set kv-resident=20480 --set pcie-frac=0.20 --set conversation-cache-mib=512 --set vram-reserve-mib=1280 --set STRATA_ATTN_LANECELL=0 --set STRATA_PREFILL_CPU_SHARE=0 --set STRATA_PREFILL_WARM=0 --set STRATA_HIP_WMMA=1 --set STRATA_HIPBLASLT_TABLE=on --save-preset "Qwen4-IQ3_XXS-256K" --restart --yes
pause
goto menu

:qwen4_128k
echo.
echo Starting Qwen4-35B-A3B (128K Fast / Low-RAM)...
set "STRATA_ARENA_PIN_GIB="
call "%STRATA_CMD%" launch --model ud-iq3_xxs --family qwen4-35b-a3b --data-dir "%STRATA_MODELS_DIR%" --context 128k --kv int8 --vision off --mtp on --tune skip --access local --port %STRATA_PORT% --set pcie-frac=0.20 --set conversation-cache-mib=512 --set vram-reserve-mib=1280 --set STRATA_ATTN_LANECELL=0 --set STRATA_PREFILL_CPU_SHARE=0 --set STRATA_PREFILL_WARM=0 --set STRATA_HIP_WMMA=1 --set STRATA_HIPBLASLT_TABLE=on --save-preset "Qwen4-IQ3_XXS-128K" --restart --yes
pause
goto menu

:qwen4_256k_vision
echo.
echo Starting Qwen4-35B-A3B (256K + CPU Vision)...
set "STRATA_ARENA_PIN_GIB="
call "%STRATA_CMD%" launch --model ud-iq3_xxs --family qwen4-35b-a3b --data-dir "%STRATA_MODELS_DIR%" --context 256k --kv int8 --vision cpu --mtp on --tune skip --access local --port %STRATA_PORT% --set prefill=3072 --set kv-resident=20480 --set pcie-frac=0.20 --set conversation-cache-mib=512 --set vram-reserve-mib=1280 --set STRATA_ATTN_LANECELL=0 --set STRATA_PREFILL_CPU_SHARE=0 --set STRATA_PREFILL_WARM=0 --set STRATA_HIP_WMMA=1 --set STRATA_HIPBLASLT_TABLE=on --save-preset "Qwen4-IQ3_XXS-256K-Vision" --restart --yes
pause
goto menu

:strata_status
echo.
call "%STRATA_CMD%" launch --status
echo.
pause
goto menu

:strata_stop
echo.
call "%STRATA_CMD%" launch --stop
echo.
pause
goto menu

:end
endlocal
exit /b 0
