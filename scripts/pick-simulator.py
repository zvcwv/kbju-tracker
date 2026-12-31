#!/usr/bin/env python3
"""Печатает UDID симулятора iPhone для make ios-check.

Имя модели не зашито: после обновления Xcode список симуляторов меняется.
Сначала берём уже запущенный iPhone, иначе первый на самой новой iOS.
"""

import json
import re
import subprocess
import sys

MIN_IOS = (26, 0)
PREFIX = "com.apple.CoreSimulator.SimRuntime.iOS-"


def pick(devices_by_runtime):
    candidates = []
    for runtime, devices in devices_by_runtime.items():
        if not runtime.startswith(PREFIX):
            continue
        version = tuple(int(part) for part in re.findall(r"\d+", runtime[len(PREFIX):]))
        if version < MIN_IOS:
            continue
        for device in devices:
            if device.get("isAvailable") and device["name"].startswith("iPhone"):
                candidates.append((device["state"] == "Booted", version, device["udid"]))
    if not candidates:
        return None
    # max возвращает первый из равных, поэтому выбор не скачет между запусками.
    return max(candidates, key=lambda item: item[:2])[2]


def main():
    output = subprocess.run(
        ["xcrun", "simctl", "list", "devices", "available", "-j"],
        check=True, capture_output=True, text=True,
    ).stdout
    udid = pick(json.loads(output)["devices"])
    if udid is None:
        sys.exit("Нет симулятора iPhone с iOS 26+. Скачай: xcodebuild -downloadPlatform iOS")
    print(udid)


if __name__ == "__main__":
    main()
