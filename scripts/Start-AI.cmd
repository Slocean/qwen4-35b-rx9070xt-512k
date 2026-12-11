@echo off
setlocal EnableExtensions

title AI Service Launcher - RX 9070 XT

:: Customize these paths and port for your machine
set "STRATA_HOME=D:\Strata"
set "STRATA_DATA_DIR=%STRATA_HOME%"
set "STRATA_COMPONENTS_DIR=%STRATA_HOME%\components"
set "STRATA_INSTALL_DIR=%STRATA_HOME%\terminal\current"
set "STRATA_MODELS_DIR=%STRATA_HOME%\models"
set "STRATA_LAUNCH_DIR=%LOCALAPPDATA%\Strata\launch"
set "STRATA_SOURCE=modelscope"
set "STRATA_PORT=2500"

:: Skip GitHub auto-update check at startup when an engine is already installed
set "STRATA_NO_ACQUIRE=1"

:: Optional extra tools (set to your local install paths)
set "COMFYUI_DIR=A:\ComfyUI"
set "LMSTUDIO_EXE=A:\LM_Studio\LM Studio\LM Studio.exe"

:: RX 9070 XT stability & performance environment flags
set "STRATA_ATTN_LANECELL=0"
set "STRATA_PREFILL_CPU_SHARE=0"
set "STRATA_PREFILL_WARM=0"
set "STRATA_HIP_WMMA=1"
set "STRATA_HIPBLASLT_TABLE=on"

set "ROCM_BIN="
for /f "delims=" %%D in ('dir /b /ad /on "%STRATA_COMPONENTS_DIR%\shapes\q4_lite\engine\*-hip-rx9070" 2^>nul') do (
    if exist "%STRATA_COMPONENTS_DIR%\shapes\q4_lite\engine\%%D\rocm\bin" set "ROCM_BIN=%STRATA_COMPONENTS_DIR%\shapes\q4_lite\engine\%%D\rocm\bin"
)
set "STRATA_BIN=%STRATA_HOME%\terminal\current\bin"
if defined ROCM_BIN (
    set "PATH=%ROCM_BIN%;%STRATA_BIN%;%PATH%"
) else (
    set "PATH=%STRATA_BIN%;%PATH%"
)
set "STRATA_CMD=%STRATA_BIN%\strata.cmd"

:menu
cls
echo ============================================================
echo        AI Service Launcher (RX 9070 XT 16GB / Strata)
echo ============================================================
echo.
echo   [1] Qwen4-IQ3_XXS  512K Coding / Long Context (k8v4, 82-112 tok/s)
echo   [2] Qwen4-IQ3_XXS  256K Balanced / Tuned      (int8, 106-133 tok/s)
echo   [3] Qwen4-IQ3_XXS  128K Fast / Low-RAM        (int8, 113-130 tok/s)
echo   [4] Qwen4-IQ3_XXS  256K + CPU Vision          (downloads ~0.9GB mmproj on first run)
echo.
echo   [5] ComfyUI (AMD ROCm)                        %COMFYUI_DIR%
echo   [6] LM Studio                                 %LMSTUDIO_EXE%
echo.
echo   [7] Show Strata server status
echo   [8] Stop running Strata server
echo.
echo   [9] Qwen4-IQ4_XS   256K Higher-Quality Q4     (int8, 88-109 tok/s, Recommended Q4)
echo  [10] Qwen4-IQ4_XS   512K Higher-Quality Q4     (k8v4, 68-90 tok/s, Tight 32GB Commit)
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
if "%choice%"=="5" goto start_comfyui
if "%choice%"=="6" goto start_lmstudio
if "%choice%"=="7" goto strata_status
if "%choice%"=="8" goto strata_stop
if "%choice%"=="9" goto qwen4_iq4_256k
if "%choice%"=="10" goto qwen4_iq4_512k
if "%choice%"=="0" goto end

echo.
echo Invalid option "%choice%", please try again.
timeout /t 2 >nul
goto menu

:qwen4_512k
echo.
echo Starting Qwen4-35B-A3B UD-IQ3_XXS (512K Coding / Long Context, k8v4 KV)...
set "STRATA_RAM_KEEP_GIB="
set "STRATA_RESIDENT_HEADROOM_GIB="
set "STRATA_ARENA_PIN_GIB=7"
call "%STRATA_CMD%" launch --model ud-iq3_xxs --family qwen4-35b-a3b --data-dir "%STRATA_MODELS_DIR%" --context 512k --kv k8v4 --vision off --mtp on --tune skip --access local --port %STRATA_PORT% --set prefill=2048 --set kv-resident=20480 --set pcie-frac=0.20 --set conversation-cache-mib=256 --set vram-reserve-mib=1280 --set STRATA_ATTN_LANECELL=0 --set STRATA_PREFILL_CPU_SHARE=0 --set STRATA_PREFILL_WARM=0 --set STRATA_HIP_WMMA=1 --set STRATA_HIPBLASLT_TABLE=on --set STRATA_ARENA_PIN_GIB=7 --save-preset "Qwen4-IQ3_XXS-512K" --restart --yes
pause
goto menu

:qwen4_256k
echo.
echo Starting Qwen4-35B-A3B UD-IQ3_XXS (256K Balanced / Tuned, int8 KV)...
set "STRATA_RAM_KEEP_GIB="
set "STRATA_RESIDENT_HEADROOM_GIB="
set "STRATA_ARENA_PIN_GIB="
call "%STRATA_CMD%" launch --model ud-iq3_xxs --family qwen4-35b-a3b --data-dir "%STRATA_MODELS_DIR%" --context 256k --kv int8 --vision off --mtp on --tune skip --access local --port %STRATA_PORT% --set prefill=3072 --set kv-resident=20480 --set pcie-frac=0.20 --set conversation-cache-mib=512 --set vram-reserve-mib=1280 --set STRATA_ATTN_LANECELL=0 --set STRATA_PREFILL_CPU_SHARE=0 --set STRATA_PREFILL_WARM=0 --set STRATA_HIP_WMMA=1 --set STRATA_HIPBLASLT_TABLE=on --save-preset "Qwen4-IQ3_XXS-256K" --restart --yes
pause
goto menu

:qwen4_128k
echo.
echo Starting Qwen4-35B-A3B UD-IQ3_XXS (128K Fast / Low-RAM, int8 KV)...
set "STRATA_RAM_KEEP_GIB="
set "STRATA_RESIDENT_HEADROOM_GIB="
set "STRATA_ARENA_PIN_GIB="
call "%STRATA_CMD%" launch --model ud-iq3_xxs --family qwen4-35b-a3b --data-dir "%STRATA_MODELS_DIR%" --context 128k --kv int8 --vision off --mtp on --tune skip --access local --port %STRATA_PORT% --set pcie-frac=0.20 --set conversation-cache-mib=512 --set vram-reserve-mib=1280 --set STRATA_ATTN_LANECELL=0 --set STRATA_PREFILL_CPU_SHARE=0 --set STRATA_PREFILL_WARM=0 --set STRATA_HIP_WMMA=1 --set STRATA_HIPBLASLT_TABLE=on --save-preset "Qwen4-IQ3_XXS-128K" --restart --yes
pause
goto menu

:qwen4_256k_vision
echo.
echo Starting Qwen4-35B-A3B UD-IQ3_XXS (256K + CPU Vision)...
set "STRATA_RAM_KEEP_GIB="
set "STRATA_RESIDENT_HEADROOM_GIB="
set "STRATA_ARENA_PIN_GIB="
call "%STRATA_CMD%" launch --model ud-iq3_xxs --family qwen4-35b-a3b --data-dir "%STRATA_MODELS_DIR%" --context 256k --kv int8 --vision cpu --mtp on --tune skip --access local --port %STRATA_PORT% --set prefill=3072 --set kv-resident=20480 --set pcie-frac=0.20 --set conversation-cache-mib=512 --set vram-reserve-mib=1280 --set STRATA_ATTN_LANECELL=0 --set STRATA_PREFILL_CPU_SHARE=0 --set STRATA_PREFILL_WARM=0 --set STRATA_HIP_WMMA=1 --set STRATA_HIPBLASLT_TABLE=on --save-preset "Qwen4-IQ3_XXS-256K-Vision" --restart --yes
pause
goto menu

:qwen4_iq4_256k
echo.
echo Starting Qwen4-35B-A3B UD-IQ4_XS (256K Higher-Quality Q4, int8 KV)...
if not exist "%STRATA_LAUNCH_DIR%\qwen4-iq4_xs-256k.json" (
    echo Missing "%STRATA_LAUNCH_DIR%\qwen4-iq4_xs-256k.json". Prepare UD-IQ4_XS first or copy configs\qwen4-iq4_xs-256k.json there.
    pause
    goto menu
)
set "STRATA_RAM_KEEP_GIB=0"
set "STRATA_RESIDENT_HEADROOM_GIB=2"
set "STRATA_ARENA_PIN_GIB=7"
call "%STRATA_CMD%" launch --stop >nul 2>&1
call "%STRATA_CMD%" serve --profile "%STRATA_LAUNCH_DIR%\qwen4-iq4_xs-256k.json" --host 127.0.0.1 --port %STRATA_PORT% --parallel 1
pause
goto menu

:qwen4_iq4_512k
echo.
echo Starting Qwen4-35B-A3B UD-IQ4_XS (512K Higher-Quality Q4, k8v4 KV)...
if not exist "%STRATA_LAUNCH_DIR%\qwen4-iq4_xs-512k.json" (
    echo Missing "%STRATA_LAUNCH_DIR%\qwen4-iq4_xs-512k.json". Prepare UD-IQ4_XS first or copy configs\qwen4-iq4_xs-512k.json there.
    pause
    goto menu
)
set "STRATA_RAM_KEEP_GIB=0"
set "STRATA_RESIDENT_HEADROOM_GIB=2"
set "STRATA_ARENA_PIN_GIB=7"
call "%STRATA_CMD%" launch --stop >nul 2>&1
call "%STRATA_CMD%" serve --profile "%STRATA_LAUNCH_DIR%\qwen4-iq4_xs-512k.json" --host 127.0.0.1 --port %STRATA_PORT% --parallel 1
pause
goto menu

:start_comfyui
if not exist "%COMFYUI_DIR%\run_amd_gpu.bat" (
    echo Not found: %COMFYUI_DIR%\run_amd_gpu.bat
    pause
    goto menu
)
echo.
echo Starting ComfyUI (AMD ROCm)...
start "ComfyUI AMD ROCm" /D "%COMFYUI_DIR%" cmd /c "run_amd_gpu.bat"
timeout /t 2 >nul
goto menu

:start_lmstudio
if not exist "%LMSTUDIO_EXE%" (
    echo Not found: %LMSTUDIO_EXE%
    pause
    goto menu
)
echo.
echo Starting LM Studio...
start "" "%LMSTUDIO_EXE%"
timeout /t 2 >nul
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
