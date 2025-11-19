<#
.SYNOPSIS
    Downloads a sequence of Rhombus video segments and combines them.

.DESCRIPTION
    This script downloads .m4v segments from a Rhombus Systems DASH stream using a provided Session ID
    and a range of segment IDs. It then attempts to combine them into a single MP4 file using ffmpeg.

.PARAMETER SessionId
    The RHOMBUS_SHARE_SESSIONID cookie value.

.PARAMETER StartId
    The starting segment ID (integer).

.PARAMETER EndId
    The ending segment ID (integer).

.PARAMETER BaseUrl
    The base URL for the segments. Defaults to the known Rhombus URL.
    Example: "https://34-215-44-160.dash.rhombussystems.com/dash/web/outbound/live/share/hbhTHtIIQtmCpLThpKFK9g/live-v2"

.PARAMETER OutputFolder
    The folder to save the downloaded files and output. Defaults to the current directory.

.EXAMPLE
    .\Download-RhombusSegments.ps1 -SessionId "MCAzY2NmMzc1NC1lNzc0LTQ5NmMtYTNjYy1mNGVkYzgxOThmMWE=" -StartId 1924259 -EndId 1924265
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$Password,

    [Parameter(Mandatory = $true)]
    [int]$StartId,

    [Parameter(Mandatory = $true)]
    [int]$EndId,

    [string]$ShareUuid = "hbhTHtIIQtmCpLThpKFK9g",
    
    [string]$BaseUrl = "https://44-251-24-14.dash.rhombussystems.com/dash/web/outbound/live/share/hbhTHtIIQtmCpLThpKFK9g/live-v2",

    [string]$OutputFolder = $PWD
)

# Ensure output directory exists
if (-not (Test-Path -Path $OutputFolder)) {
    New-Item -ItemType Directory -Path $OutputFolder | Out-Null
}

# Check for ffmpeg
$ffmpegPath = "C:\Users\littl\AppData\Local\Microsoft\WinGet\Links\ffmpeg.exe"
if (Test-Path $ffmpegPath) {
    $ffmpegCommand = Get-Command $ffmpegPath -ErrorAction SilentlyContinue
    $hasFfmpeg = $true
}
else {
    $ffmpegCommand = Get-Command "ffmpeg" -ErrorAction SilentlyContinue
    $hasFfmpeg = $null -ne $ffmpegCommand
}

if (-not $hasFfmpeg) {
    Write-Warning "ffmpeg not found in PATH or at $ffmpegPath. Segments will be downloaded but not combined."
}

# --- Automatic Login Step ---
Write-Host "Authenticating with Rhombus..." -ForegroundColor Cyan
$authUrl = "https://web.rhombussystems.com/auth/v2/share/authenticate?_rs=0"
$authBody = @{
    shareUuid = $ShareUuid
    type      = "live"
    password  = $Password
} | ConvertTo-Json

$authHeaders = @{
    "Content-Type"  = "application/json"
    "Origin"        = "https://console.rhombussystems.com"
    "Referer"       = "https://console.rhombussystems.com/"
    "User-Agent"    = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    "x-auth-scheme" = "share2"
    "x-share-id"    = $ShareUuid
}

Write-Host "[LOG] POST $authUrl" -ForegroundColor DarkGray
Write-Host "[LOG] Body: $authBody" -ForegroundColor DarkGray

try {
    $authResponse = Invoke-WebRequest -Uri $authUrl -Method Post -Body $authBody -Headers $authHeaders -SessionVariable "rhombusSession" -ErrorAction Stop
    
    $SessionId = $null

    # Method 1: Session Variable (Best for maintaining state)
    if ($rhombusSession -and $rhombusSession.Cookies) {
        $cookies = $rhombusSession.Cookies.GetCookies($authUrl)
        $sessionCookie = $cookies | Where-Object { $_.Name -eq "RHOMBUS_SHARE_SESSIONID" }
        if ($sessionCookie) {
            $SessionId = $sessionCookie.Value
        }
    }

    # Method 2: Set-Cookie Header (Fallback)
    if (-not $SessionId) {
        $setCookieHeaders = $authResponse.Headers["Set-Cookie"]
        if ($setCookieHeaders) {
            # Ensure it's an array for iteration to handle multiple Set-Cookie headers correctly
            if ($setCookieHeaders -is [string]) { $setCookieHeaders = @($setCookieHeaders) }
            
            foreach ($header in $setCookieHeaders) {
                if ($header -match "RHOMBUS_SHARE_SESSIONID=([^;]+)") {
                    $SessionId = $matches[1]
                    break
                }
            }
        }
    }
    
    if ($SessionId) {
        Write-Host "Successfully authenticated! Session ID: $SessionId" -ForegroundColor Green
    }
    else {
        # Debugging info
        Write-Warning "Available Headers: $($authResponse.Headers.Keys -join ', ')"
        throw "Could not find RHOMBUS_SHARE_SESSIONID in login response."
    }
}
catch {
    Write-Error "Authentication failed: $_"
    exit
}

$tempDir = Join-Path $OutputFolder "segments_temp_$(Get-Date -Format 'yyyyMMddHHmmss')"
New-Item -ItemType Directory -Path $tempDir | Out-Null

Write-Host "Downloading segments $StartId to $EndId..." -ForegroundColor Cyan

$downloadedFiles = @()

for ($id = $StartId; $id -le $EndId; $id++) {
    $fileName = "seg_$id.m4v"
    $outputFile = Join-Path $tempDir $fileName
    $url = "$BaseUrl/$fileName?_rs=0&_ds="
    
    # Construct headers for GET
    $headers = @{
        "Cookie"        = "RHOMBUS_SHARE_SESSIONID=$SessionId"
        "Origin"        = "https://console.rhombussystems.com"
        "Referer"       = "https://console.rhombussystems.com/"
        "User-Agent"    = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
        "x-auth-scheme" = "share2"
        "x-share-id"    = $ShareUuid
    }

    # Construct headers for OPTIONS (Preflight)
    $optionsHeaders = @{
        "Origin"                         = "https://console.rhombussystems.com"
        "Referer"                        = "https://console.rhombussystems.com/"
        "Access-Control-Request-Method"  = "GET"
        "Access-Control-Request-Headers" = "x-auth-scheme,x-share-id"
        "User-Agent"                     = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    }

    try {
        Write-Host "[LOG] OPTIONS $url" -ForegroundColor DarkGray
        # Send OPTIONS request (simulate browser preflight)
        Invoke-WebRequest -Uri $url -Method Options -Headers $optionsHeaders -ErrorAction SilentlyContinue | Out-Null

        Write-Host "[LOG] GET $url" -ForegroundColor DarkGray
        Write-Host "Downloading $fileName..." -NoNewline
        Invoke-WebRequest -Uri $url -Headers $headers -OutFile $outputFile -ErrorAction Stop
        Write-Host " Done." -ForegroundColor Green
        $downloadedFiles += $outputFile
    }
    catch {
        Write-Host " Failed!" -ForegroundColor Red
        Write-Host "[LOG] Error Details: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "[LOG] Status Code: $($_.Exception.Response.StatusCode.value__)" -ForegroundColor Red
        Write-Error "Failed to download segment $id : $_"
        # Optional: Decide whether to stop or continue. Stopping is safer for concatenation.
        break
    }
}

if ($downloadedFiles.Count -eq 0) {
    Write-Error "No files downloaded."
    exit
}

if ($hasFfmpeg) {
    Write-Host "Combining files..." -ForegroundColor Cyan
    
    # Create file list for ffmpeg
    $listFile = Join-Path $tempDir "files.txt"
    $listContent = $downloadedFiles | ForEach-Object { "file '$_'" }
    $listContent | Set-Content -Path $listFile -Encoding ASCII

    $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $finalOutput = Join-Path $OutputFolder "rhombus_video_$timestamp.mp4"

    # Run ffmpeg concat
    # -f concat: use concat demuxer
    # -safe 0: allow unsafe file paths (absolute paths)
    # -c copy: stream copy (no re-encoding)
    $ffmpegArgs = @("-f", "concat", "-safe", "0", "-i", "$listFile", "-c", "copy", "$finalOutput", "-y")
    
    $process = Start-Process -FilePath $ffmpegPath -ArgumentList $ffmpegArgs -NoNewWindow -PassThru -Wait
    
    if ($process.ExitCode -eq 0) {
        Write-Host "Successfully created: $finalOutput" -ForegroundColor Green
        
        # Cleanup
        Remove-Item -Path $tempDir -Recurse -Force
    }
    else {
        Write-Error "ffmpeg failed with exit code $($process.ExitCode). Segments are saved in $tempDir"
    }
}
else {
    Write-Host "Segments downloaded to $tempDir" -ForegroundColor Yellow
    Write-Host "Install ffmpeg to automatically combine them in the future."
}
