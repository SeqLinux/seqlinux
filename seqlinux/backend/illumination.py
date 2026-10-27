"""Expose supported ThinkPad lighting only; never touch power or mute LEDs."""
from pathlib import Path
from common import read, run


def is_thinkpad() -> bool:
    """Require both the vendor and ThinkPad family; missing DMI fails closed."""
    root = Path("/sys/class/dmi/id")
    vendor = read(root / "sys_vendor").casefold()
    products = [read(root / field).casefold() for field in ("product_name", "product_version", "product_family")]
    return vendor in {"lenovo", "ibm"} and any("thinkpad" in product for product in products)


def devices() -> list[dict]:
    if not is_thinkpad():
        return []
    result = []
    for path in Path("/sys/class/leds").glob("*"):
        if "kbd_backlight" not in path.name and path.name != "tpacpi::thinklight":
            continue
        maximum = int(read(path / "max_brightness", "0"))
        if maximum > 0:
            result.append({"id": path.name, "name": "ThinkLight" if "thinklight" in path.name else "Keyboard backlight",
                           "value": int(read(path / "brightness", "0")), "maximum": maximum})
    return result


def get() -> dict:
    return {"isThinkPad": is_thinkpad(), "devices": devices()}


def apply(payload: dict) -> None:
    device = next((item for item in devices() if item["id"] == payload.get("id")), None)
    if device is None:
        raise ValueError("Keyboard lighting device is unavailable")
    value = int(payload.get("value", -1))
    if not 0 <= value <= device["maximum"]:
        raise ValueError("Invalid keyboard lighting level")
    run(["brightnessctl", "--device", device["id"], "set", str(value)])
