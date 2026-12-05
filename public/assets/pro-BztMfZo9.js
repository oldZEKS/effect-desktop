import * as mb from './mediabunny-BOhmV4zl.js';

export async function exportAnimatedShaderAsVideoBlob({
  canvas,
  drawFrame,
  fps = 30,
  durationSec = 5,
  format = 'mp4',
  resolveExportFormat
}) {
  const totalFrames = Math.max(1, Math.round(fps * durationSec));
  const frameIntervalMs = 1000 / fps;
  const frameIntervalUs = Math.round(1_000_000 / fps);

  // Even dimensions required for H.264 / AVC1 encoding
  const width = canvas.width & -2;
  const height = canvas.height & -2;

  const isMp4 = format === 'mp4';
  const target = new mb.a(); // BufferTarget
  const output = new mb.O({
    format: isMp4 ? new mb.M() : new mb.W(),
    target
  });

  const pixels = width * height;
  const bitrate = Math.max(2_500_000, Math.min(30_000_000, Math.round(pixels * fps * 0.15)));

  const videoTrack = new mb.V({
    codec: isMp4 ? 'avc' : 'vp9',
    bitrate: bitrate
  });

  output.addVideoTrack(videoTrack);
  await output.start();

  for (let i = 0; i < totalFrames; i++) {
    const timeMs = i * frameIntervalMs;
    const timeUs = Math.round(i * frameIntervalUs);

    // Call app's drawFrame which renders the WebGL canvas at exact time
    drawFrame(timeMs);

    // Capture WebGL canvas as VideoFrame
    const vf = new VideoFrame(canvas, {
      timestamp: timeUs,
      duration: frameIntervalUs
    });

    const sample = new mb.b(vf);
    await videoTrack.add(sample); sample.close(); vf.close();
  }

  await output.finalize();

  const mimeType = isMp4 ? 'video/mp4' : 'video/webm';
  const blob = new Blob([target.buffer], { type: mimeType });

  return {
    blob: blob,
    format: isMp4 ? 'mp4' : 'webm',
    source: 'webcodecs'
  };
}

export async function exportAnimatedShaderAsFrames({
  canvas,
  drawFrame,
  baseName = 'sequence',
  fps = 30,
  durationSec = 5
}) {
  const totalFrames = Math.max(1, Math.round(fps * durationSec));
  const frameIntervalMs = 1000 / fps;

  for (let i = 0; i < totalFrames; i++) {
    const timeMs = i * frameIntervalMs;
    drawFrame(timeMs);
    const frameNumber = String(i + 1).padStart(4, '0');
    const blob = await new Promise(r => canvas.toBlob(r, 'image/png'));
    if (blob) {
      const a = document.createElement('a');
      a.href = URL.createObjectURL(blob);
      a.download = `${baseName}_${frameNumber}.png`;
      document.body.appendChild(a);
      a.click();
      document.body.removeChild(a);
      setTimeout(() => URL.revokeObjectURL(a.href), 1000);
      await new Promise(r => setTimeout(r, 30));
    }
  }
}

export async function exportVideoAsFrames({
  videoBlob,
  canvas,
  setInputFrame,
  drawFrame,
  baseName = 'sequence',
  fps = 30,
  maxDurationSec = 60
}) {
  const url = URL.createObjectURL(videoBlob);
  const video = document.createElement('video');
  video.muted = true;
  video.playsInline = true;
  video.src = url;

  await new Promise((resolve, reject) => {
    video.onloadedmetadata = resolve;
    video.onerror = reject;
  });

  const durationSec = Number.isFinite(video.duration) && video.duration > 0
    ? Math.min(video.duration, maxDurationSec)
    : Math.min(5, maxDurationSec);
  const totalFrames = Math.max(1, Math.round(fps * durationSec));
  const frameIntervalSec = 1 / fps;
  const frameIntervalMs = 1000 / fps;

  for (let i = 0; i < totalFrames; i++) {
    const timeSec = Math.min(i * frameIntervalSec, durationSec);
    video.currentTime = timeSec;
    await new Promise(r => {
      video.onseeked = r;
      setTimeout(r, 60);
    });

    if (setInputFrame) setInputFrame(video);
    if (drawFrame) drawFrame(i * frameIntervalMs);

    const frameNumber = String(i + 1).padStart(4, '0');
    const blob = await new Promise(r => canvas.toBlob(r, 'image/png'));
    if (blob) {
      const a = document.createElement('a');
      a.href = URL.createObjectURL(blob);
      a.download = `${baseName}_${frameNumber}.png`;
      document.body.appendChild(a);
      a.click();
      document.body.removeChild(a);
      setTimeout(() => URL.revokeObjectURL(a.href), 1000);
      await new Promise(r => setTimeout(r, 30));
    }
  }

  URL.revokeObjectURL(url);
}

export async function encodeVideoFrames({
  videoBlob,
  canvas,
  graph,
  nodes,
  setInputFrame,
  drawFrame,
  fps = 30,
  maxDurationSec = 60,
  format = 'mp4',
  bitrate = 6_000_000
}) {
  const url = URL.createObjectURL(videoBlob);
  const video = document.createElement('video');
  video.muted = true;
  video.playsInline = true;
  video.src = url;

  await new Promise((resolve, reject) => {
    video.onloadedmetadata = resolve;
    video.onerror = reject;
  });

  const durationSec = Number.isFinite(video.duration) && video.duration > 0
    ? Math.min(video.duration, maxDurationSec)
    : Math.min(5, maxDurationSec);
  const totalFrames = Math.max(1, Math.round(fps * durationSec));
  const frameIntervalSec = 1 / fps;
  const frameIntervalMs = 1000 / fps;
  const frameIntervalUs = Math.round(1_000_000 / fps);

  const isMp4 = format === 'mp4';
  const target = new mb.a();
  const output = new mb.O({
    format: isMp4 ? new mb.M() : new mb.W(),
    target
  });

  const pixels = (canvas.width & -2) * (canvas.height & -2);
  const calculatedBitrate = bitrate || Math.max(2_500_000, Math.min(30_000_000, Math.round(pixels * fps * 0.15)));

  const videoTrack = new mb.V({
    codec: isMp4 ? 'avc' : 'vp9',
    bitrate: calculatedBitrate
  });

  output.addVideoTrack(videoTrack);
  await output.start();

  for (let i = 0; i < totalFrames; i++) {
    const timeSec = Math.min(i * frameIntervalSec, durationSec);
    video.currentTime = timeSec;
    await new Promise(r => {
      video.onseeked = r;
      setTimeout(r, 60);
    });

    if (setInputFrame) setInputFrame(video);
    if (drawFrame) drawFrame(i * frameIntervalMs);

    const vf = new VideoFrame(canvas, {
      timestamp: Math.round(i * frameIntervalUs),
      duration: frameIntervalUs
    });
    const s = new mb.b(vf); await videoTrack.add(s); s.close();
    vf.close();
  }

  await output.finalize();
  URL.revokeObjectURL(url);

  return new Blob([target.buffer], { type: isMp4 ? 'video/mp4' : 'video/webm' });
}

export async function applyTexture(file, node, channel) {
  const url = URL.createObjectURL(file);
  const img = new Image();
  img.crossOrigin = 'anonymous';
  await new Promise((resolve, reject) => {
    img.onload = resolve;
    img.onerror = reject;
    img.src = url;
  });
  if (node && typeof node.setImage === 'function') {
    node.setImage(img, channel);
  }
  URL.revokeObjectURL(url);
}

// Module property groups expected by the export bundle.
export const p = {
  exportAnimatedShaderAsFrames,
  exportAnimatedShaderAsVideoBlob,
  exportVideoAsFrames
};

export const t = {
  applyTexture
};

export const w = {
  encodeVideoFrames
};

export default {
  p,
  t,
  w,
  exportAnimatedShaderAsFrames,
  exportAnimatedShaderAsVideoBlob,
  exportVideoAsFrames,
  applyTexture,
  encodeVideoFrames
};

export const tier = 'pro';

