@echo off
setlocal enabledelayedexpansion

:: === SETTINGS ===
set "ffmpeg=C:\ffmpeg\bin\ffmpeg.exe"
set "ffprobe=C:\ffmpeg\bin\ffprobe.exe"
set "outputDir=%USERPROFILE%\Videos\Compressed"
set /a target_size_bytes=10*1024*1024
set /a audio_bitrate_kbps=96
:: =================

:: Input file (remove quotes if present)
set "input=%~1"
if "%input%"=="" (
    echo No input file specified.
    echo Drag and drop a video file onto this script.
    pause
    exit /b
)

if not exist "%input%" (
    echo File not found: %input%
    pause
    exit /b
)

:: Create output folder if it doesn't exist
if not exist "%outputDir%" mkdir "%outputDir%"

:: File name parts
set "fileName=%~nx1"
set "fileNameNoExt=%~n1"
set "fileExt=%~x1"

:: Check for existing file and find next available name
set "output=%outputDir%\%fileName%"
set /a counter=1

:checkfile
if exist "!output!" (
    set "output=%outputDir%\%fileNameNoExt% (!counter!)%fileExt%"
    set /a counter+=1
    goto checkfile
)

:: Get duration using ffprobe and save to temp file
set "tempfile=%temp%\duration_%random%.txt"
"%ffprobe%" -v error -show_entries format=duration -of csv=p=0 "%input%" > "%tempfile%" 2>&1

:: Read duration from file
set /p duration_raw=<"%tempfile%"
del "%tempfile%"

:: Parse duration - convert to integer seconds (round up)
:: Use PowerShell for reliable floating point math
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "[Math]::Ceiling([double]'%duration_raw%')"`) do set duration_int=%%i

:: Safety check
if "%duration_int%"=="" set duration_int=1
if %duration_int% LEQ 0 set duration_int=1

:: Calculate bitrates (we need to be conservative to stay under 10MB)
:: Total bits available = target_size_bytes * 8
:: Total seconds = duration_int
:: Audio bits = audio_bitrate_kbps * 1000 * duration_int
:: Video bits = total_bits - audio_bits
:: Video bitrate = video_bits / duration_int

:: Use PowerShell for accurate calculation
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "$targetBits=%target_size_bytes%*8; $audioBits=%audio_bitrate_kbps%*1000*%duration_int%; $videoBits=$targetBits-$audioBits; $videoBitrate=[Math]::Floor($videoBits/%duration_int%); Write-Output $videoBitrate"`) do set video_bitrate_bps=%%i

:: Convert to kbps for display
set /a video_bitrate_kbps=%video_bitrate_bps%/1000
set /a total_bitrate_kbps=%video_bitrate_kbps%+%audio_bitrate_kbps%

:: Safety check - minimum video bitrate
if %video_bitrate_kbps% LSS 100 (
    echo Warning: Video is too long for 10MB target with decent quality.
    echo Calculated video bitrate: %video_bitrate_kbps% kbps
    echo Using minimum 100 kbps instead.
    set video_bitrate_kbps=100
    set /a video_bitrate_bps=100000
)

:: Get just the output filename for display
for %%F in ("!output!") do set "outputFileName=%%~nxF"

echo.
echo ========================================
echo Input: %fileName%
echo Duration: %duration_int% seconds (raw: %duration_raw%)
echo Target: 10 MB max
echo Video bitrate: %video_bitrate_kbps% kbps
echo Audio bitrate: %audio_bitrate_kbps% kbps
echo Total bitrate: %total_bitrate_kbps% kbps
echo Output: !outputFileName!
echo ========================================
echo.

:: Single-pass encoding with CRF + maxrate for better quality within size limit
echo Encoding...
"%ffmpeg%" -i "%input%" ^
    -c:v libx264 ^
    -b:v %video_bitrate_bps% ^
    -maxrate %video_bitrate_bps% ^
    -bufsize %video_bitrate_bps% ^
    -preset medium ^
    -profile:v high ^
    -movflags +faststart ^
    -c:a aac -b:a %audio_bitrate_kbps%k ^
    -y "!output!"

if errorlevel 1 (
    echo.
    echo ========================================
    echo ERROR: Encoding failed!
    echo ========================================
    pause
    exit /b 1
)

echo.
echo ========================================
echo SUCCESS!
echo ========================================

:: Show actual file size
for %%F in ("!output!") do set /a actual_size_bytes=%%~zF
set /a actual_size_mb=%actual_size_bytes%/1024/1024
set /a actual_size_kb=%actual_size_bytes%/1024

echo.
echo Saved: !output!
echo Size: %actual_size_mb%.%actual_size_kb:~0,2% MB (%actual_size_kb% KB)

:: Check if over 10MB
if %actual_size_mb% GEQ 10 (
    set /a excess_kb=%actual_size_kb%-10240
    echo WARNING: File is !excess_kb! KB over 10MB target!
)

echo ========================================
start "" "%outputDir%"

pause
