import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import imageio_ffmpeg
import requests
from PIL import Image, ImageDraw

BASE_DIR = Path(r"D:\abhawa_app")
ENV_PATH = Path(r"D:\Reels-Studio\.env")
BUILD_DIR = BASE_DIR / ".promo_build"
OUTPUT_VIDEO = BASE_DIR / "promo_video.mp4"
CHROME_PATH = r"C:\Program Files\Google\Chrome\Application\chrome.exe"

WIDTH = 1080
HEIGHT = 1920
FPS = 30

SCENES = [
    {
        "id": 1,
        "name": "Homepage",
        "image": BASE_DIR / "screenshot.png",
        "voiceover": "নিজের উপজেলার লাইভ আবহাওয়া, বাতাসের গতি ও বায়ুমান—সব এখন এক অ্যাপে, আবহাওয়া!",
        "top_badge": "🌦️ লাইভ আবহাওয়া ও বায়ুমান",
        "caption": "নিজের উপজেলার লাইভ তাপমাত্রা, বাতাসের গতি ও বায়ুমান",
        # (start_scale, start_cx, start_cy, end_scale, end_cx, end_cy)
        "zoom": (1.0, 0.50, 0.45, 1.32, 0.50, 0.38),
    },
    {
        "id": 2,
        "name": "Map",
        "image": BASE_DIR / "Screenshot4.png",
        "voiceover": "দেখুন বাংলাদেশের ৬৪ জেলার লাইভ তাপমাত্রা, বৃষ্টির রাডার ও ভূমিকম্পের সতর্কতা।",
        "top_badge": "🗺️ ৬৪ জেলার ম্যাপ ও রাডার",
        "caption": "লাইভ তাপমাত্রা, বৃষ্টির রাডার ও ভূমিকম্পের সতর্কতা",
        "zoom": (1.05, 0.42, 0.40, 1.32, 0.56, 0.58),
    },
    {
        "id": 3,
        "name": "Prayer",
        "image": BASE_DIR / "Screenshot3.png",
        "voiceover": "সাথে পাচ্ছেন ৫ ওয়াক্ত নামাজের শুরু ও শেষ সময়, বাংলা ও হিজরি তারিখ এবং ক্বিবলা কম্পাস।",
        "top_badge": "🕌 নামাজের সময়সূচি ও ক্বিবলা",
        "caption": "৫ ওয়াক্ত নামাজের শুরু-শেষ সময়, বাংলা ও হিজরি তারিখ",
        "zoom": (1.0, 0.50, 0.45, 1.28, 0.50, 0.62),
    },
    {
        "id": 4,
        "name": "Alerts",
        "image": BASE_DIR / "Screenshot2.png",
        "voiceover": "উপরের বেল আইকন থেকে অ্যাপ নোটিফিকেশন চালু করুন, আর এলার্ট ট্যাবে গিয়ে মাত্র ১০ সেকেন্ডে ফ্রি SMS এলার্ট রেজিস্ট্রেশন করুন—ইন্টারনেট ছাড়াই দুর্যোগের সতর্কতা পৌঁছাবে আপনার ফোনে!",
        "top_badge": "📲 ১০০% ফ্রি SMS দুর্যোগ এলার্ট",
        "caption": "ইন্টারনেট ছাড়াই দুর্যোগের সতর্কতা পৌঁছাবে আপনার ফোনে!",
        "zoom": (1.12, 0.68, 0.14, 1.26, 0.50, 0.72),
    },
    {
        "id": 5,
        "name": "Outro",
        "image": BASE_DIR / "poster.png",
        "voiceover": "সম্পূর্ণ ফ্রি ও বিজ্ঞাপনমুক্ত! ডাউনলোড করতে ভিজিট করুন স্ক্রিনে দেওয়া ওয়েবসাইটে।",
        "top_badge": "⭐ সম্পূর্ণ ফ্রি ও বিজ্ঞাপনমুক্ত",
        "caption": "ডাউনলোড: iamfazlulhaque20-arch.github.io/abhawa-app",
        "zoom": (1.0, 0.50, 0.50, 1.08, 0.50, 0.50),
    },
]


def load_env(path: Path) -> dict[str, str]:
    env = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        env[k.strip()] = v.strip().strip('"').strip("'")
    return env


def generate_tts(api_key: str, voice_id: str, text: str, out_path: Path) -> None:
    if out_path.exists() and out_path.stat().st_size > 1024:
        print(f"  [TTS] Using cached {out_path.name}")
        return
    url = f"https://api.elevenlabs.io/v1/text-to-speech/{voice_id}"
    headers = {
        "xi-api-key": api_key,
        "Content-Type": "application/json",
        "Accept": "audio/mpeg",
    }
    payload = {
        "text": text,
        "model_id": "eleven_multilingual_v2",
        "voice_settings": {
            "stability": 0.5,
            "similarity_boost": 0.75,
        },
    }
    resp = requests.post(url, json=payload, headers=headers, timeout=60)
    if resp.status_code != 200:
        raise RuntimeError(f"ElevenLabs API error {resp.status_code}: {resp.text}")
    out_path.write_bytes(resp.content)
    print(f"  [TTS] Generated {out_path.name} ({len(resp.content)} bytes)")


def get_audio_duration(ffmpeg_exe: str, audio_path: Path) -> float:
    res = subprocess.run(
        [ffmpeg_exe, "-i", str(audio_path)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    m = re.search(r"Duration:\s*(\d+):(\d+):(\d+\.\d+)", res.stderr)
    if not m:
        raise RuntimeError(f"Could not parse duration for {audio_path}")
    h, mn, s = int(m.group(1)), int(m.group(2)), float(m.group(3))
    return h * 3600 + mn * 60 + s


def create_gradient_bg(out_path: Path) -> None:
    if out_path.exists():
        return
    img = Image.new("RGB", (WIDTH, HEIGHT))
    draw = ImageDraw.Draw(img)
    # Deep sky-blue gradient: #0A2E63 -> #0D47A1 -> #1E88E5
    c1 = (10, 46, 99)
    c2 = (13, 71, 161)
    c3 = (30, 136, 229)
    for y in range(HEIGHT):
        t = y / (HEIGHT - 1)
        if t < 0.5:
            u = t * 2
            r = int(c1[0] + (c2[0] - c1[0]) * u)
            g = int(c1[1] + (c2[1] - c1[1]) * u)
            b = int(c1[2] + (c2[2] - c1[2]) * u)
        else:
            u = (t - 0.5) * 2
            r = int(c2[0] + (c3[0] - c2[0]) * u)
            g = int(c2[1] + (c3[1] - c2[1]) * u)
            b = int(c2[2] + (c3[2] - c2[2]) * u)
        draw.line([(0, y), (WIDTH, y)], fill=(r, g, b))
    img.save(out_path)


def render_caption_overlay(top_badge: str, caption: str, out_path: Path) -> None:
    """Render transparent 1080x1920 PNG with crisp Bengali text via headless Chrome."""
    html = f"""<!DOCTYPE html>
<html lang="bn">
<head>
<meta charset="UTF-8" />
<link href="https://fonts.googleapis.com/css2?family=Hind+Siliguri:wght@600;700&family=Noto+Sans+Bengali:wght@600;700&display=swap" rel="stylesheet" />
<style>
  * {{ margin: 0; padding: 0; box-sizing: border-box; }}
  html, body {{
    width: 1080px;
    height: 1920px;
    background: transparent !important;
    font-family: 'Hind Siliguri', 'Noto Sans Bengali', sans-serif;
    overflow: hidden;
    position: relative;
  }}
  .top-wrap {{
    position: absolute;
    top: 72px;
    left: 0;
    width: 100%;
    display: flex;
    justify-content: center;
  }}
  .top-badge {{
    background: #FFD54F;
    color: #0A2540;
    font-size: 38px;
    font-weight: 700;
    padding: 14px 38px;
    border-radius: 999px;
    box-shadow: 0 10px 28px rgba(0, 0, 0, 0.35);
  }}
  .bottom-wrap {{
    position: absolute;
    bottom: 84px;
    left: 52px;
    right: 52px;
    background: rgba(10, 25, 55, 0.86);
    border: 2px solid rgba(255, 213, 79, 0.65);
    border-radius: 28px;
    padding: 26px 34px;
    text-align: center;
    box-shadow: 0 16px 40px rgba(0, 0, 0, 0.45);
  }}
  .caption-text {{
    color: #FFFFFF;
    font-size: 40px;
    font-weight: 700;
    line-height: 1.35;
    text-shadow: 0 2px 10px rgba(0, 0, 0, 0.4);
  }}
</style>
</head>
<body>
  <div class="top-wrap">
    <div class="top-badge">{top_badge}</div>
  </div>
  <div class="bottom-wrap">
    <div class="caption-text">{caption}</div>
  </div>
</body>
</html>"""
    with tempfile.NamedTemporaryFile("w", suffix=".html", encoding="utf-8", delete=False) as tf:
        tf.write(html)
        html_path = Path(tf.name)

    try:
        subprocess.run(
            [
                CHROME_PATH,
                "--headless=new",
                "--disable-gpu",
                "--default-background-color=00000000",
                f"--window-size={WIDTH},{HEIGHT}",
                "--virtual-time-budget=4000",
                f"--screenshot={out_path}",
                html_path.as_uri(),
            ],
            check=True,
            capture_output=True,
        )
    finally:
        html_path.unlink(missing_ok=True)


def render_scene_video(
    ffmpeg_exe: str,
    bg_path: Path,
    scene: dict,
    audio_path: Path,
    overlay_path: Path,
    duration: float,
    out_mp4: Path,
) -> None:
    frames = max(1, int(round(duration * FPS)))
    s0, cx0, cy0, s1, cx1, cy1 = scene["zoom"]

    # Prepare a framed 1080x1920 base image of the screenshot/poster?
    # Better: use zoompan on the input image scaled to fit 920x1540 inside 1080x1920,
    # then overlay on the gradient background, then overlay the caption PNG.
    # For zoompan: zoompan outputs 920x1540 at 30fps with smooth linear interpolation.
    box_w, box_h = 920, 1540
    if scene["name"] == "Outro":
        box_w, box_h = 1000, 1250

    z_expr = f"{s0}+({s1}-{s0})*on/{frames}"
    x_expr = f"iw*({cx0}+({cx1}-{cx0})*on/{frames})-iw/zoom/2"
    y_expr = f"ih*({cy0}+({cy1}-{cy0})*on/{frames})-ih/zoom/2"

    filter_complex = (
        f"[1:v]scale=2160:-1,zoompan=z='{z_expr}':x='{x_expr}':y='{y_expr}':"
        f"d={frames}:s={box_w}x{box_h}:fps={FPS}[fg];"
        f"[0:v][fg]overlay=(W-w)/2:(H-h)/2[bgfg];"
        f"[bgfg][2:v]overlay=0:0,format=yuv420p[v]"
    )

    cmd = [
        ffmpeg_exe,
        "-y",
        "-loop", "1", "-t", f"{duration:.3f}", "-i", str(bg_path),
        "-i", str(scene["image"]),
        "-loop", "1", "-t", f"{duration:.3f}", "-i", str(overlay_path),
        "-i", str(audio_path),
        "-filter_complex", filter_complex,
        "-map", "[v]",
        "-map", "3:a",
        "-c:v", "libx264",
        "-preset", "medium",
        "-crf", "20",
        "-c:a", "aac",
        "-b:a", "192k",
        "-ar", "44100",
        "-shortest",
        str(out_mp4),
    ]
    subprocess.run(cmd, check=True, capture_output=True)


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    env = load_env(ENV_PATH)
    api_key = env.get("ELEVENLABS_API_KEY")
    voice_id = env.get("ELEVENLABS_VOICE_ID")
    if not api_key or not voice_id:
        raise RuntimeError("Missing ELEVENLABS_API_KEY or ELEVENLABS_VOICE_ID in .env")

    ffmpeg_exe = imageio_ffmpeg.get_ffmpeg_exe()
    bg_path = BUILD_DIR / "bg_gradient.png"
    create_gradient_bg(bg_path)

    scene_mp4s = []
    for scene in SCENES:
        sid = scene["id"]
        print(f"Processing Scene {sid}: {scene['name']}...")
        audio_path = BUILD_DIR / f"scene_{sid}.mp3"
        generate_tts(api_key, voice_id, scene["voiceover"], audio_path)
        duration = get_audio_duration(ffmpeg_exe, audio_path) + 0.35
        print(f"  [Audio] Duration: {duration:.2f}s")

        overlay_path = BUILD_DIR / f"overlay_{sid}.png"
        render_caption_overlay(scene["top_badge"], scene["caption"], overlay_path)

        scene_mp4 = BUILD_DIR / f"scene_{sid}.mp4"
        render_scene_video(ffmpeg_exe, bg_path, scene, audio_path, overlay_path, duration, scene_mp4)
        scene_mp4s.append(scene_mp4)
        print(f"  [Video] Rendered {scene_mp4.name}")

    concat_list = BUILD_DIR / "concat.txt"
    concat_list.write_text(
        "\n".join(f"file '{p.as_posix()}'" for p in scene_mp4s),
        encoding="utf-8",
    )

    print("Concatenating final promo_video.mp4...")
    subprocess.run(
        [
            ffmpeg_exe,
            "-y",
            "-f", "concat",
            "-safe", "0",
            "-i", str(concat_list),
            "-c:v", "copy",
            "-c:a", "aac",
            "-b:a", "192k",
            "-movflags", "+faststart",
            str(OUTPUT_VIDEO),
        ],
        check=True,
        capture_output=True,
    )
    print(f"Done! Saved {OUTPUT_VIDEO} ({OUTPUT_VIDEO.stat().st_size / (1024*1024):.2f} MB)")


if __name__ == "__main__":
    main()
