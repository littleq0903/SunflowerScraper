// Popup script
// Popup script

const startBtn = document.getElementById('startBtn');
const stopBtn = document.getElementById('stopBtn');
const resetBtn = document.getElementById('resetBtn');
const statusText = document.getElementById('statusText');
const capturedCount = document.getElementById('capturedCount');
const firstSegmentText = document.getElementById('firstSegment');
const latestSegmentText = document.getElementById('latestSegment');
const segmentDurationText = document.getElementById('segmentDuration');

// Update status on load
updateStatus();

// Start capturing
startBtn.addEventListener('click', () => {
    chrome.runtime.sendMessage({
        action: 'startCapture'
    }, (response) => {
        if (response.status === 'started') {
            startBtn.disabled = true;
            stopBtn.disabled = false;
            statusText.textContent = '🎥 Capturing all segments...';
        }
    });
});

// Stop capturing
stopBtn.addEventListener('click', () => {
    chrome.runtime.sendMessage({ action: 'stopCapture' }, (response) => {
        if (response.status === 'stopped') {
            startBtn.disabled = false;
            stopBtn.disabled = true;
            statusText.textContent = '✅ Capture stopped';
            updateStatus();
        }
    });
});

// Reset statistics
resetBtn.addEventListener('click', () => {
    chrome.runtime.sendMessage({ action: 'resetStats' }, (response) => {
        if (response.status === 'reset') {
            firstSegmentText.textContent = '—';
            latestSegmentText.textContent = '—';
            segmentDurationText.textContent = '—';
        }
    });
});

// Copy FFmpeg command
const copyBtn = document.getElementById('copyBtn');
copyBtn.addEventListener('click', () => {
    const command = `cd $env:USERPROFILE\\Downloads\\rhombus_segments
Get-ChildItem seg_*.m4v | Sort-Object Name | ForEach-Object { "file '$($_.FullName)'" } | Out-File -Encoding ASCII filelist.txt
C:\\Users\\littl\\AppData\\Local\\Microsoft\\WinGet\\Links\\ffmpeg.exe -f concat -safe 0 -i filelist.txt -c copy output.mp4`;

    navigator.clipboard.writeText(command).then(() => {
        const originalText = copyBtn.innerHTML;
        copyBtn.innerHTML = '<span class="emoji">✅</span>Copied!';
        copyBtn.style.background = '#45a049';

        setTimeout(() => {
            copyBtn.innerHTML = originalText;
            copyBtn.style.background = '#4CAF50';
        }, 2000);
    }).catch(err => {
        alert('Failed to copy: ' + err);
    });
});

// Update status periodically
function updateStatus() {
    chrome.runtime.sendMessage({ action: 'getStatus' }, (response) => {
        if (response.isCapturing) {
            startBtn.disabled = true;
            stopBtn.disabled = false;
            statusText.textContent = '🎥 Capturing in progress...';
        } else {
            startBtn.disabled = false;
            stopBtn.disabled = true;
            if (response.capturedCount > 0) {
                statusText.textContent = `✅ Ready (last session: ${response.capturedCount} segments)`;
            } else {
                statusText.textContent = 'Ready to capture';
            }
        }
        capturedCount.textContent = response.capturedCount || 0;

        // Update segment statistics
        firstSegmentText.textContent = response.firstSeenSegmentId !== null ? response.firstSeenSegmentId : '—';
        latestSegmentText.textContent = response.latestSegmentId !== null ? response.latestSegmentId : '—';
        segmentDurationText.textContent = response.segmentDuration !== null ? response.segmentDuration : '—';
    });
}

// Update status every 2 seconds
setInterval(updateStatus, 2000);
