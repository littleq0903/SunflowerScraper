# Rhombus Video Downloader - Chrome Extension

## Installation

1. Open Chrome and go to: `chrome://extensions/`
2. Enable **Developer mode** (toggle in top-right corner)
3. Click **Load unpacked**
4. Select the folder: `f:\Downloads\SunflowerScraper\chrome-extension`

## Usage

1. **Click the extension icon** in your Chrome toolbar (purple/blue icon)
2. **Set the segment ID range**:
   - Start ID: e.g., `1925390`
   - End ID: e.g., `1925393`
3. **Click "Start Capturing"**
4. **Navigate to the Rhombus page** and play the video
5. The extension will **automatically intercept and download** all segments in the range
6. Downloads will be saved to: `C:\Users\littl\Downloads\rhombus_segments\`
7. **Click "Stop Capturing"** when done

## How It Works

The extension intercepts the actual HTTP requests made by the Rhombus video player. This bypasses all JavaScript/CORS restrictions because it captures the authentic requests with all the correct cookies and headers automatically.

## Combining Videos

After downloading, combine the segments with FFmpeg:

```powershell
cd $env:USERPROFILE\Downloads\rhombus_segments
Get-ChildItem seg_*.m4v | Sort-Object Name | ForEach-Object { "file '$($_.FullName)'" } | Out-File -Encoding ASCII filelist.txt
C:\Users\littl\AppData\Local\Microsoft\WinGet\Links\ffmpeg.exe -f concat -safe 0 -i filelist.txt -c copy output.mp4
```

## Troubleshooting

- If the extension doesn't appear, make sure you selected the correct folder
- If no segments are captured, check that the segment IDs match what's playing
- The badge on the extension icon shows how many segments have been captured
