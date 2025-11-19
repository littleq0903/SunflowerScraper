// Background service worker for intercepting video segment requests

let isCapturing = false;
let capturedSegments = [];
let downloadedSegmentIds = new Set(); // Track which segments we've already downloaded
let firstSeenSegmentId = null;
let latestSegmentId = null;
let segmentDuration = null; // in seconds

// Listen for messages from popup
chrome.runtime.onMessage.addListener((request, sender, sendResponse) => {
    if (request.action === 'startCapture') {
        isCapturing = true;
        capturedSegments = [];
        downloadedSegmentIds.clear(); // Clear the tracking set
        console.log('Started capturing all segments');
        sendResponse({ status: 'started' });
    } else if (request.action === 'stopCapture') {
        isCapturing = false;
        console.log('Stopped capturing');
        sendResponse({ status: 'stopped' });
    } else if (request.action === 'getStatus') {
        sendResponse({
            isCapturing: isCapturing,
            capturedCount: capturedSegments.length,
            segments: capturedSegments,
            firstSeenSegmentId: firstSeenSegmentId,
            latestSegmentId: latestSegmentId,
            segmentDuration: segmentDuration
        });
    } else if (request.action === 'resetStats') {
        firstSeenSegmentId = null;
        latestSegmentId = null;
        segmentDuration = null;
        downloadedSegmentIds.clear();
        sendResponse({ status: 'reset' });
    }
    return true;
});

// Intercept video segment requests to track IDs and estimate duration
chrome.webRequest.onCompleted.addListener(
    async (details) => {
        // Check if this is a segment request
        const urlMatch = details.url.match(/seg_(\d+)\.m4v/);
        if (!urlMatch) return;

        const segmentId = parseInt(urlMatch[1]);

        // Track first seen segment
        if (firstSeenSegmentId === null || segmentId < firstSeenSegmentId) {
            firstSeenSegmentId = segmentId;
        }

        // Track latest segment
        if (latestSegmentId === null || segmentId > latestSegmentId) {
            latestSegmentId = segmentId;

            // Estimate segment duration
            if (segmentDuration === null) {
                segmentDuration = 2; // Default estimate: 2 seconds per segment
            }
        }

        // If capturing is NOT enabled, just track stats and return
        if (!isCapturing) return;

        // Check if we've already downloaded this segment
        if (downloadedSegmentIds.has(segmentId)) {
            console.log(`Skipping duplicate: seg_${segmentId}.m4v`);
            return;
        }

        // Mark this segment as being downloaded
        downloadedSegmentIds.add(segmentId);

        // Download the segment
        const filename = `seg_${segmentId}.m4v`;

        console.log(`Capturing segment: ${filename} from ${details.url}`);

        try {
            // Fetch the video with credentials to get the blob
            const response = await fetch(details.url, {
                credentials: 'include',
                headers: {
                    'x-auth-scheme': 'share2',
                    'x-share-id': 'hbhTHtIIQtmCpLThpKFK9g'
                }
            });

            if (!response.ok) {
                console.error(`Failed to fetch ${filename}: ${response.status} ${response.statusText}`);
                downloadedSegmentIds.delete(segmentId); // Remove from set so we can retry
                return;
            }

            const blob = await response.blob();

            // Convert blob to array buffer, then to base64 data URL with proper MIME type
            const arrayBuffer = await blob.arrayBuffer();
            const base64 = btoa(String.fromCharCode(...new Uint8Array(arrayBuffer)));
            const dataUrl = `data:video/mp4;base64,${base64}`;

            chrome.downloads.download({
                url: dataUrl,
                filename: `rhombus_segments/${filename}`,
                saveAs: false,
                conflictAction: 'uniquify'
            }, (downloadId) => {
                if (chrome.runtime.lastError) {
                    console.error(`Failed to download ${filename}:`, chrome.runtime.lastError);
                    downloadedSegmentIds.delete(segmentId); // Remove from set so we can retry
                } else {
                    capturedSegments.push({
                        id: segmentId,
                        filename: filename,
                        downloadId: downloadId,
                        timestamp: new Date().toISOString()
                    });
                    console.log(`✅ Downloaded: ${filename} (${(blob.size / 1024 / 1024).toFixed(2)} MB)`);

                    // Update badge
                    chrome.action.setBadgeText({ text: capturedSegments.length.toString() });
                    chrome.action.setBadgeBackgroundColor({ color: '#4CAF50' });
                }
            });
        } catch (error) {
            console.error(`Error downloading ${filename}:`, error);
            downloadedSegmentIds.delete(segmentId); // Remove from set so we can retry
        }
    },
    {
        urls: ["https://*.dash.rhombussystems.com/*/seg_*.m4v*"]
    }
);

// Reset badge when extension loads
chrome.action.setBadgeText({ text: '' });
