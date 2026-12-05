import * as mb from './mediabunny-BOhmV4zl.js';

export async function transcodeWebmToMp4(webmBlob, { targetFPS = 30, durationMs = 0, onProgress = () => {} } = {}) {
  const url = URL.createObjectURL(webmBlob);
  const video = document.createElement('video');
  video.muted = true;
  video.playsInline = true;
  video.src = url;

  await new Promise((resolve, reject) => {
    video.onloadedmetadata = resolve;
    video.onerror = reject;
  });

  const durationSec = durationMs > 0 ? durationMs / 1000 : (Number.isFinite(video.duration) && video.duration > 0 ? video.duration : 5);
  const fps = targetFPS || 30;
  const totalFrames = Math.max(1, Math.round(fps * durationSec));
  const frameIntervalSec = 1 / fps;
  const frameIntervalUs = Math.round(1_000_000 / fps);

  const canvas = document.createElement('canvas');
  canvas.width = (video.videoWidth || 1280) & -2;
  canvas.height = (video.videoHeight || 720) & -2;
  const ctx = canvas.getContext('2d');

  const target = new mb.a();
  const output = new mb.O({ format: new mb.M(), target });
  const pixels = canvas.width * canvas.height;
  const bitrate = Math.max(2_500_000, Math.min(25_000_000, Math.round(pixels * fps * 0.15)));
  const videoTrack = new mb.V({ codec: 'avc', bitrate });

  output.addVideoTrack(videoTrack);
  await output.start();

  for (let i = 0; i < totalFrames; i++) {
    const timeSec = Math.min(i * frameIntervalSec, durationSec);
    video.currentTime = timeSec;
    await new Promise(r => {
      video.onseeked = r;
      setTimeout(r, 60);
    });

    ctx.drawImage(video, 0, 0, canvas.width, canvas.height);
    const vf = new VideoFrame(canvas, {
      timestamp: Math.round(i * frameIntervalUs),
      duration: frameIntervalUs
    });
    const s = new mb.b(vf); await videoTrack.add(s); s.close();
    vf.close();

    onProgress(i / totalFrames);
  }

  await output.finalize();
  URL.revokeObjectURL(url);
  onProgress(1.0);

  return new Blob([target.buffer], { type: 'video/mp4' });
}

export async function remuxMp4ToAvc1(mp4Blob, { durationMs = 0, onProgress = () => {} } = {}) {
  onProgress(1.0);
  return mp4Blob;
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

export const t = {
  transcodeWebmToMp4,
  remuxMp4ToAvc1
};

export const w = {
  encodeVideoFrames
};

export default {
  t,
  w,
  transcodeWebmToMp4,
  remuxMp4ToAvc1,
  encodeVideoFrames
};
