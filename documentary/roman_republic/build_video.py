#!/usr/bin/env python3
"""Build the 1080p documentary from original reconstructions and generated narration."""
from pathlib import Path
import subprocess
import imageio_ffmpeg
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
WORK = ROOT / "work" / "video"
WORK.mkdir(parents=True, exist_ok=True)
FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()
FONT_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
FONT_SANS = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"

# Durations total exactly 600 seconds. Repeated source images use different slow zooms.
segments = [
    ("01_hook_senate.png", 15, "CAESAR WAS MURDERED FOR THE REPUBLIC", True),
    ("02_republic_forum.png", 33, "ROME'S REPUBLIC", True),
    ("02_republic_forum.png", 25, "THE INSTITUTIONS SURVIVED", True),
    ("03_gracchi_land.png", 33, "133 B.C.E. — TIBERIUS GRACCHUS", True),
    ("03_gracchi_land.png", 34, "A VIOLENT PRECEDENT", True),
    ("04_sulla_march.png", 34, "88 B.C.E. — SULLA MARCHES ON ROME", True),
    ("04_sulla_march.png", 33, "AN ARMY ENTERS THE CITY", True),
    ("11_analysis_card.png", 3, "", False),
    ("05_proscriptions.png", 30, "82–79 B.C.E. — PROSCRIPTION", True),
    ("05_proscriptions.png", 30, "PROPERTY AND POWER", True),
    ("06_triumvirate.png", 43, "60 B.C.E. — THE FIRST TRIUMVIRATE", True),
    ("06_triumvirate.png", 31, "POWER OUTSIDE ORDINARY OFFICE", True),
    ("07_rubicon.png", 37, "49 B.C.E. — THE RUBICON", True),
    ("07_rubicon.png", 34, "CIVIL WAR", True),
    ("11_analysis_card.png", 3, "", False),
    ("08_caesar_aftermath.png", 27, "44 B.C.E. — CAESAR IS KILLED", True),
    ("08_caesar_aftermath.png", 25, "THE REPUBLIC IS NOT RESTORED", True),
    ("09_actium.png", 30, "31 B.C.E. — ACTIUM", True),
    ("10_augustus_settlement.png", 21, "27 B.C.E. — AUGUSTUS", True),
    ("10_augustus_settlement.png", 27, "RESTORATION IN WORDS", True),
    ("11_analysis_card.png", 27, "", False),
    ("12_final_card.png", 25, "", False),
]
assert sum(d for _, d, _, _ in segments) == 600


def cover(image: Image.Image, width=1920, height=1080) -> Image.Image:
    image = image.convert("RGB")
    scale = max(width / image.width, height / image.height)
    image = image.resize((round(image.width * scale), round(image.height * scale)), Image.Resampling.LANCZOS)
    x = (image.width - width) // 2
    y = (image.height - height) // 2
    return image.crop((x, y, x + width, y + height))


def font_fit(draw, text, max_width, size=39):
    while size > 18:
        font = ImageFont.truetype(FONT_BOLD, size)
        if draw.textbbox((0, 0), text, font=font)[2] <= max_width:
            return font
        size -= 1
    return ImageFont.truetype(FONT_BOLD, 18)


def frame_for(image_path, title, reconstruction, index):
    image = cover(Image.open(image_path))
    canvas = image.convert("RGBA")
    d = ImageDraw.Draw(canvas)
    if title:
        d.rounded_rectangle((55, 890, 1135, 1008), radius=12, fill=(15, 23, 32, 190))
        font = font_fit(d, title, 1000)
        d.text((83, 925), title, font=font, fill=(248, 241, 229, 255))
    if reconstruction:
        label = "DRAMATIZED RECONSTRUCTION"
        font = ImageFont.truetype(FONT_SANS, 19)
        box = d.textbbox((0, 0), label, font=font)
        x = 1920 - (box[2] - box[0]) - 55
        d.text((x, 42), label, font=font, fill=(231, 217, 194, 190))
    out = WORK / f"frame_{index:02d}.png"
    canvas.convert("RGB").save(out, quality=95)
    return out


clips = []
for i, (image_name, duration, title, reconstruction_label) in enumerate(segments, 1):
    image = ROOT / "assets" / "images" / image_name
    frame = frame_for(image, title, reconstruction_label, i)
    clip = WORK / f"clip_{i:02d}.mp4"
    fade_out = max(0, duration - 0.5)
    zoom_speed = "0.00010" if i % 2 else "0.000075"
    filters = ",".join([
        f"zoompan=z='min(zoom+{zoom_speed},1.075)':d=1:x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':s=1920x1080:fps=30",
        "fade=t=in:st=0:d=0.45",
        f"fade=t=out:st={fade_out}:d=0.45",
    ])
    cmd = [
        FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
        "-loop", "1", "-framerate", "30", "-i", str(frame),
        "-t", str(duration), "-vf", filters, "-an",
        "-c:v", "libx264", "-preset", "medium", "-crf", "23",
        "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(clip),
    ]
    print(f"[{i}/{len(segments)}] {image_name} — {duration}s")
    subprocess.run(cmd, check=True)
    clips.append(clip)

concat = WORK / "concat.txt"
concat.write_text("".join(f"file '{clip.name}'\n" for clip in clips), encoding="utf-8")
visual = WORK / "visual_600s.mp4"
subprocess.run([
    FFMPEG, "-y", "-hide_banner", "-loglevel", "error", "-f", "concat", "-safe", "0",
    "-i", str(concat), "-c", "copy", str(visual)
], cwd=WORK, check=True)

final = ROOT / "final" / "fall_of_the_roman_republic_1080p.mp4"
audio = ROOT / "work" / "mix_audio.m4a"
subprocess.run([
    FFMPEG, "-y", "-hide_banner", "-loglevel", "error", "-i", str(visual), "-i", str(audio),
    "-map", "0:v:0", "-map", "1:a:0", "-t", "600", "-c:v", "copy", "-c:a", "aac", "-b:a", "160k",
    "-movflags", "+faststart", str(final)
], check=True)

print(final)
