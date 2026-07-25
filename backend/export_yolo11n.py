"""
Правильный экспорт YOLO11n в LiteRT (TFLite) INT8 или FP32 для Flutter.
В новых версиях ultralytics TFLite = LiteRT.
"""
import os
import shutil
from pathlib import Path

from ultralytics import YOLO

model = YOLO("yolo11n.pt")
model_name = "yolo11n"

print(f"[INFO] Exporting {model_name} to LiteRT (TFLite) FP32...")

# FP32 — максимальная совместимость с ultralytics_yolo пакетом
export_result = model.export(
    format="tflite",
    imgsz=640,
    # Без half/int8 = FP32
)

print(f"[INFO] Export result: {export_result}")

# Ищем результат
tflite_files = sorted(Path(".").rglob("yolo11n*.tflite"))
print(f"[INFO] Found tflite files: {tflite_files}")

if tflite_files:
    src = tflite_files[0]
    dst = Path("../frontend/assets/ml/yolo11n.tflite")
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src, dst)
    size_mb = dst.stat().st_size / 1024 / 1024
    print(f"[SUCCESS] Copied to: {dst}  ({size_mb:.1f} MB)")
else:
    # Ищем в подпапках (ultralytics создаёт папку с именем модели)
    all_tflite = list(Path(".").rglob("*.tflite"))
    print(f"[INFO] All tflite files: {all_tflite}")
    if all_tflite:
        # Берём самый новый
        src = max(all_tflite, key=lambda p: p.stat().st_mtime)
        dst = Path("../frontend/assets/ml/yolo11n.tflite")
        shutil.copy2(src, dst)
        size_mb = dst.stat().st_size / 1024 / 1024
        print(f"[SUCCESS] Copied {src.name} to {dst}  ({size_mb:.1f} MB)")
    else:
        print("[ERROR] No tflite file found!")
