#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把新的蝶祈动作素材转换为桌宠可直接播放的 320x320 透明 PNG 序列并登记元数据。

示例（440 画布的 WebP 动作，统一缩放到与现有动作一致的 320 画布）：
  python scripts/import-action.py --source "C:/path/new-actions.zip" --source-action stargaze \
      --id stargaze --name "仰望星空" --aliases "看星星,星空,stargaze" \
      --description "聊到星空、夜晚、梦想或安静地看星星时" --weight 2

素材要求：优先读取源中的 webp 动画（RGBA 透明）；其次 GIF；最后才是 PNG 帧序列。
注意：本项目收到的 `dieqi-action-library.zip` 里 `frames/*.png` 是不透明黑底，
程序会自动拒绝 alpha 全 255 的帧，请保留 webp/ 作为透明源。
依赖：开发机 Python 3.10 + Pillow（不随安装包分发）。
"""
import argparse
import io
import json
import math
import sys
import zipfile
from pathlib import Path

from PIL import Image


def load_source_frames(source: Path, action: str):
    """返回 (frames:[RGBA Image], description)。"""
    if zipfile.is_zipfile(source):
        z = zipfile.ZipFile(source)
        names = z.namelist()
        # 1) webp/<action>.webp 最优先（保留半透明边缘）
        webps = [n for n in names if n.lower().endswith(".webp") and Path(n).stem.lower() == action.lower()]
        if webps:
            return decode_stream(io.BytesIO(z.read(webps[0]))), f"webp:{webps[0]}"
        # 2) gif/<action>.gif
        gifs = [n for n in names if n.lower().endswith(".gif") and Path(n).stem.lower() == action.lower()]
        if gifs:
            return decode_stream(io.BytesIO(z.read(gifs[0]))), f"gif:{gifs[0]}"
        # 3) frames/<action>/*.png
        pngs = sorted(
            [n for n in names if n.lower().endswith(".png") and f"/{action}/" in n.lower() or
             n.lower().startswith(f"{action}/") and n.lower().endswith(".png")]
        )
        if pngs:
            return decode_png_list([Image.open(io.BytesIO(z.read(n))).convert("RGBA") for n in pngs]), f"png:{len(pngs)} frames"
        # 4) 文件夹中直接找 PNG
        pngs = sorted([n for n in names if n.lower().endswith(".png") and action.lower() in n.lower()])
        if pngs:
            return decode_png_list([Image.open(io.BytesIO(z.read(n))).convert("RGBA") for n in pngs]), f"png:{len(pngs)} frames"
        raise SystemExit(f"在压缩包中找不到动作 '{action}' 的 webp/gif/png 素材。")

    if source.is_dir():
        for candidate in [source / "webp" / f"{action}.webp", source / f"{action}.webp"]:
            if candidate.is_file():
                return decode_stream(candidate), f"webp:{candidate.name}"
        for candidate in [source / "gif" / f"{action}.gif", source / f"{action}.gif"]:
            if candidate.is_file():
                return decode_stream(candidate), f"gif:{candidate.name}"
        for directory in [source / "frames" / action, source / action, source]:
            if directory.is_dir():
                pngs = sorted(directory.glob("*.png"))
                if pngs and (directory != source or any(p.name.lower() == f"frame_000.png" for p in pngs)):
                    return decode_png_list([Image.open(p).convert("RGBA") for p in pngs]), f"png:{len(pngs)} frames"
        raise SystemExit(f"在目录中找不到动作 '{action}' 的 webp/gif/png 素材。")
    raise SystemExit(f"源路径不存在：{source}")


def decode_stream(stream):
    im = Image.open(stream)
    frames = []
    n = getattr(im, "n_frames", 1)
    for i in range(n):
        im.seek(i)
        frames.append(im.convert("RGBA").copy())
    return frames


def decode_png_list(images):
    return [im.copy() for im in images]


def check_alpha(frames, source_desc):
    if not frames:
        raise SystemExit("素材没有任何帧。")
    for i, frame in enumerate(frames):
        alpha = frame.getchannel("A")
        lo, hi = alpha.getextrema()
        if lo == 255:
            raise SystemExit(
                f"第 {i} 帧没有透明通道（alpha 全为 255），直接使用会出现黑底/白底方块。"
                "请改用素材中的 webp/ 或 gif/ 透明版本作为源。"
            )


def main():
    apr = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    apr.add_argument("--source", required=True, help="动作 zip 或素材目录")
    apr.add_argument("--source-action", default="", help="素材中的动作名（默认同 --id）")
    apr.add_argument("--id", required=True, help="新动作 id（小写字母/数字/短横线）")
    apr.add_argument("--name", default="", help="中文显示名（默认同 id）")
    apr.add_argument("--aliases", default="", help="逗号分隔别名，供 AI 解析")
    apr.add_argument("--description", default="", help="给 AI 的适用场景说明（建议写何时不适合）")
    apr.add_argument("--loop", choices=["loop", "once"], default="loop", help="循环或只播一遍")
    apr.add_argument("--no-ai", action="store_true", help="不允许 AI 选择")
    apr.add_argument("--no-idle-random", action="store_true", help="不参与待机随机")
    apr.add_argument("--weight", type=int, default=1, help="待机随机权重（0 表示不参与）")
    apr.add_argument("--fps", type=float, default=12.0, help="帧率（默认 12fps ≈ 83ms/帧）")
    apr.add_argument("--root", default=str(Path(__file__).resolve().parent.parent), help="项目根目录")
    apr.add_argument("--scale", type=float, default=307.0 / 386.0, help="统一缩放系数（默认 0.79534，适用于 440 画布→320）")
    apr.add_argument("--canvas", type=int, default=320)
    apr.add_argument("--anchor-bottom", type=int, default=320)
    apr.add_argument("--anchor-center-x", type=int, default=160)
    apr.add_argument("--source-bottom", type=int, default=419)
    apr.add_argument("--source-center-x", type=int, default=220)
    apr.add_argument("--force", action="store_true", help="覆盖同名动作目录")
    args = apr.parse_args()

    action_id = args.id.strip()
    if not action_id or not all(c.isalnum() or c in "-_" for c in action_id):
        raise SystemExit("--id 只能包含字母、数字、短横线或下划线。")
    source_action = args.source_action.strip() or action_id
    root = Path(args.root).resolve()
    app_dir = root / "app"
    frames_dir = app_dir / "assets" / "frames" / action_id
    if frames_dir.exists() and not args.force:
        raise SystemExit(f"动作目录已存在：{frames_dir}（如需覆盖请加 --force）")

    frames, desc = load_source_frames(Path(args.source), source_action)
    check_alpha(frames, desc)
    w, h = frames[0].size
    new_w, new_h = max(1, round(w * args.scale)), max(1, round(h * args.scale))
    paste_x = round(args.anchor_center_x - args.source_center_x * args.scale)
    paste_y = round(args.anchor_bottom - args.source_bottom * args.scale)

    frames_dir.mkdir(parents=True, exist_ok=True)
    for old in frames_dir.glob("*.png"):
        old.unlink()
    for i, frame in enumerate(frames):
        resized = frame.resize((new_w, new_h), Image.Resampling.LANCZOS)
        canvas = Image.new("RGBA", (args.canvas, args.canvas), (0, 0, 0, 0))
        canvas.alpha_composite(resized, (paste_x, paste_y))
        canvas.save(frames_dir / f"frame_{i:03d}.png", optimize=True)

    meta_path = app_dir / "assets" / "actions.json"
    meta = json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {"version": 1, "default": "idle", "actions": []}
    meta["actions"] = [a for a in meta.get("actions", []) if a.get("id") != action_id]
    meta["actions"].append({
        "id": action_id,
        "name": args.name.strip() or action_id,
        "aliases": [a.strip() for a in args.aliases.split(",") if a.strip()],
        "description": args.description.strip() or f"未提供动作说明，请根据动作 id「{action_id}」的字面含义判断",
        "interactive": True,
        "aiEnabled": not args.no_ai,
        "idleRandom": (not args.no_idle_random) and args.weight > 0,
        "idleRandomWeight": max(0, args.weight),
        "loopMode": args.loop,
        "frameIntervalMs": max(30, round(1000.0 / args.fps)),
    })
    meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(f"Imported '{action_id}' from {desc}")
    print(f"  frames: {len(frames)} × {args.canvas}x{args.canvas} RGBA -> {frames_dir}")
    print(f"  affine: scale={args.scale:.5f}, resize={w}x{h}->{new_w}x{new_h}, paste=({paste_x},{paste_y})")
    print(f"  metadata: {meta_path} (AI={'on' if not args.no_ai else 'off'}, idleRandom={'on' if (not args.no_idle_random and args.weight > 0) else 'off'}, loop={args.loop})")
    print("Run: pwsh -NoProfile -STA -ExecutionPolicy Bypass -File app\\dieqi-pet.ps1 -ActionCatalogTest")


if __name__ == "__main__":
    main()
