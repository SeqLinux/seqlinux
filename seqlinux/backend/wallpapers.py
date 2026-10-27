"""Use the existing awww daemon and persist only explicitly selected wallpapers."""
from pathlib import Path
import re
from urllib.parse import unquote, urlparse
from common import run, state, save_section

EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".gif", ".bmp"}


def get() -> dict:
    roots = [Path.home() / "Pictures/SeqLinux", Path("/usr/share/backgrounds"), Path("/usr/share/wallpapers")]
    images = []
    for root in roots:
        if root.is_dir():
            for path in sorted(root.rglob("*")):
                if path.is_file() and path.suffix.lower() in EXTENSIONS:
                    images.append({"path": str(path), "url": path.as_uri(), "name": path.stem})
                    if len(images) >= 180:
                        break
        if len(images) >= 180:
            break
    return {"images": images, "current": run(["awww", "query"]), "saved": state().get("wallpapers", {})}


def apply(payload: dict, persist=True) -> None:
    value = payload.get("path", "")
    if value.startswith("file:"):
        url = urlparse(value)
        if url.netloc not in {"", "localhost"}:
            raise ValueError("Only local image files are supported")
        value = unquote(url.path)
    path = Path(value).expanduser().resolve()
    if not path.is_file() or path.suffix.lower() not in EXTENSIONS:
        raise ValueError("Select an existing supported image file")
    output = payload.get("output", "")
    if output and not re.fullmatch(r"[A-Za-z0-9_.:-]+", output):
        raise ValueError("Invalid display name")
    resize = payload.get("resize", "crop")
    if resize not in {"crop", "fit", "stretch", "no"}:
        raise ValueError("Invalid wallpaper fit")
    command = ["awww", "img", str(path), "--resize", resize, "--transition-type", "fade", "--transition-duration", "0.3"]
    if output:
        command += ["--outputs", output]
    run(command)
    if persist:
        saved = state().get("wallpapers", {})
        saved[output or "all"] = {"path": str(path), "output": output, "resize": resize}
        save_section("wallpapers", saved)


def restore() -> None:
    saved = state().get("wallpapers", {})
    if not saved:
        default = Path("/usr/share/backgrounds/seqlinux/default.png")
        if default.is_file():
            apply({"path": str(default)}, persist=False)
        return
    available = set(re.findall(r"(?:^|:\s*)([\w.-]+):\s*\d+x\d+", run(["awww", "query"]), re.MULTILINE))
    for key in sorted(saved, key=lambda key: key != "all"):
        if key != "all" and key not in available:
            continue
        apply(saved[key], persist=False)
