<#
.SYNOPSIS
    Downloads Rhombus video segments using browser automation.

.DESCRIPTION
    This script uses Selenium/browser automation to download video segments through your browser,
    bypassing network restrictions that affect PowerShell's Invoke-WebRequest.

.EXAMPLE
    .\Download-RhombusSegments-Browser.ps1 -Password "Marshmallow620" -StartId 1924801 -EndId 1924814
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

Write-Host @"
=============================================================================
BROWSER-BASED DOWNLOAD METHOD
=============================================================================

Since PowerShell cannot connect to the Rhombus video server directly,
you'll need to download the segments manually through your browser's
developer console.

STEPS:
1. Open your browser and navigate to:
   https://console.rhombussystems.com/share/live/$ShareUuid/

2. Log in with password: $Password

3. Open Developer Tools (F12)

4. Go to the "Console" tab

5. Copy and paste this JavaScript code:

=============================================================================
"@

$jsCode = @"
// Rhombus Video Segment Downloader
(async function() {
    const baseUrl = '$BaseUrl';
    const startId = $StartId;
    const endId = $EndId;
    const shareUuid = '$ShareUuid';
    
    console.log('🎬 Starting download of segments ' + startId + ' to ' + endId);
    
    for (let id = startId; id <= endId; id++) {
        const fileName = 'seg_' + id + '.m4v';
        const url = baseUrl + '/' + fileName + '?_rs=0&_ds=';
        
        try {
            console.log('⏳ Downloading ' + fileName + '...');
            const response = await fetch(url, {
                headers: {
                    'x-auth-scheme': 'share2',
                    'x-share-id': shareUuid
                }
            });
            
            if (!response.ok) {
                console.error('❌ Failed to download ' + fileName + ': ' + response.status);
                continue;
            }
            
            const blob = await response.blob();
            const a = document.createElement('a');
            a.href = URL.createObjectURL(blob);
            a.download = fileName;
            document.body.appendChild(a);
            a.click();
            document.body.removeChild(a);
            URL.revokeObjectURL(a.href);
            
            console.log('✅ Downloaded ' + fileName + ' (' + (blob.size / 1024 / 1024).toFixed(2) + ' MB)');
            
            // Small delay to avoid overwhelming the browser
            await new Promise(resolve => setTimeout(resolve, 500));
        } catch (error) {
            console.error('❌ Error downloading ' + fileName + ':', error);
        }
    }
    
    console.log('🎉 Download complete! Check your Downloads folder.');
})();
"@

Write-Host $jsCode -ForegroundColor Cyan

Write-Host @"

=============================================================================

6. Press Enter to execute

8. After all segments are downloaded, you can combine them using this PowerShell command:

"@

$ffmpegPath = "C:\Users\littl\AppData\Local\Microsoft\WinGet\Links\ffmpeg.exe"

Write-Host @"
   cd `$env:USERPROFILE\Downloads
   Get-ChildItem seg_*.m4v | Sort-Object Name | ForEach-Object { "file '`$(`$_.FullName)'" } | Out-File -Encoding ASCII filelist.txt
   $ffmpegPath -f concat -safe 0 -i filelist.txt -c copy output.mp4

=============================================================================
"@ -ForegroundColor Green
