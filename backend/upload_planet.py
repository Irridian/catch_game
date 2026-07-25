import os
import sys
import math
import time
import requests

try:
    import boto3
except ImportError:
    print("Ошибка: Пакет 'boto3' не установлен.")
    print("Пожалуйста, установите его перед запуском: pip install boto3 requests")
    sys.exit(1)

# Данные авторизации Bunny S3
ACCESS_KEY_ID = "gamecatch"
SECRET_ACCESS_KEY = "fe27f5b1-58bc-44a4-b3a72356b423-1fdd-4d9c"
ENDPOINT_URL = "https://de-s3.storage.bunnycdn.com"
BUCKET_NAME = "gamecatch"
OBJECT_KEY = "20250120.pmtiles"

# Источник
SOURCE_URL = "https://build.protomaps.com/20250120.pmtiles"

# Размер чанка (50 МБ). Идеальный размер для стабильной отправки
CHUNK_SIZE = 50 * 1024 * 1024 

def upload_planet():
    # Инициализация S3 клиента
    s3 = boto3.client(
        "s3",
        aws_access_key_id=ACCESS_KEY_ID,
        aws_secret_access_key=SECRET_ACCESS_KEY,
        endpoint_url=ENDPOINT_URL
    )

    print("Шаг 1: Получение размера исходного файла...")
    try:
        res = requests.head(SOURCE_URL)
        total_size = int(res.headers.get("content-length", 0))
        if total_size == 0:
            raise ValueError("Не удалось получить размер файла от Protomaps.")
    except Exception as e:
        print(f"Ошибка при подключении к источнику: {e}")
        return

    num_chunks = math.ceil(total_size / CHUNK_SIZE)
    print(f"Размер файла: {total_size / (1024**3):.2f} GB ({total_size} байт)")
    print(f"Размер чанка: {CHUNK_SIZE / (1024**2):.1f} MB")
    print(f"Всего чанков: {num_chunks}")

    print("\nШаг 2: Поиск активных сессий загрузки (для дозагрузки)...")
    upload_id = None
    uploaded_parts = {}

    try:
        uploads = s3.list_multipart_uploads(Bucket=BUCKET_NAME)
        if "Uploads" in uploads:
            for u in uploads["Uploads"]:
                if u["Key"] == OBJECT_KEY:
                    upload_id = u["UploadId"]
                    print(f"Найдена незавершенная сессия: {upload_id}")
                    break
    except Exception as e:
        print(f"Предупреждение при поиске сессий (возможно, их нет): {e}")

    # Если нашли сессию, получаем список уже успешно загруженных чанков
    if upload_id:
        try:
            paginator = s3.get_paginator('list_parts')
            for page in paginator.paginate(Bucket=BUCKET_NAME, Key=OBJECT_KEY, UploadId=upload_id):
                if 'Parts' in page:
                    for p in page['Parts']:
                        uploaded_parts[p['PartNumber']] = p['ETag']
            print(f"Возобновляем загрузку. Уже загружено чанков: {len(uploaded_parts)} из {num_chunks}")
        except Exception as e:
            print(f"Не удалось получить список чанков: {e}. Начнем заново.")
            upload_id = None

    # Если сессии нет, создаем новую
    if not upload_id:
        print("Создаем новую сессию загрузки...")
        mp = s3.create_multipart_upload(Bucket=BUCKET_NAME, Key=OBJECT_KEY)
        upload_id = mp["UploadId"]

    parts = []
    
    # Сначала добавим те чанки, которые уже были успешно загружены в прошлый раз
    for part_num, etag in uploaded_parts.items():
        parts.append({"PartNumber": part_num, "ETag": etag})

    print("\nШаг 3: Запуск потоковой загрузки по частям...")
    try:
        for i in range(num_chunks):
            part_number = i + 1
            
            # Пропускаем, если этот чанк уже загружен
            if part_number in uploaded_parts:
                continue

            start = i * CHUNK_SIZE
            end = min((i + 1) * CHUNK_SIZE - 1, total_size - 1)
            chunk_len = end - start + 1

            # Попытки загрузить конкретный чанк
            success = False
            for attempt in range(5):
                try:
                    # Скачиваем только нужный диапазон байт (HTTP Range Request)
                    headers = {"Range": f"bytes={start}-{end}"}
                    response = requests.get(SOURCE_URL, headers=headers, timeout=45)
                    response.raise_for_status()
                    data = response.content

                    if len(data) != chunk_len:
                        raise ValueError(f"Размер чанка не совпадает: получили {len(data)}, ожидали {chunk_len}")

                    # Отправляем этот чанк в Bunny S3
                    t_start = time.time()
                    part = s3.upload_part(
                        Bucket=BUCKET_NAME,
                        Key=OBJECT_KEY,
                        PartNumber=part_number,
                        UploadId=upload_id,
                        Body=data
                    )
                    t_end = time.time()
                    speed = (chunk_len / (1024**2)) / (t_end - t_start)

                    parts.append({"PartNumber": part_number, "ETag": part["ETag"]})
                    success = True
                    percent = (part_number / num_chunks) * 100
                    print(f"[{percent:.2f}%] Чанк {part_number}/{num_chunks} отправлен ({chunk_len / (1024**2):.1f} MB) за {t_end - t_start:.1f} сек. Скорость: {speed:.2f} MB/s")
                    break
                except Exception as e:
                    print(f"\nОшибка на чанке {part_number} (попытка {attempt + 1}/5): {e}")
                    time.sleep(5)  # Пауза перед повтором

            if not success:
                raise RuntimeError(f"Не удалось загрузить чанк {part_number} после 5 попыток.")

    except (KeyboardInterrupt, SystemExit):
        print("\nЗагрузка прервана пользователем. Вы можете запустить скрипт снова, он продолжит с того же места.")
        sys.exit(0)
    except Exception as e:
        print(f"\nКритическая ошибка во время загрузки: {e}")
        print("Вы можете запустить скрипт снова, чтобы продолжить.")
        sys.exit(1)

    print("\nШаг 4: Финализация загрузки в Bunny S3...")
    # Сортируем части по номеру (требование S3 API)
    parts.sort(key=lambda x: x["PartNumber"])
    
    try:
        s3.complete_multipart_upload(
            Bucket=BUCKET_NAME,
            Key=OBJECT_KEY,
            UploadId=upload_id,
            MultipartUpload={"Parts": parts}
        )
        print("Поздравляем! Карта всей планеты успешно загружена в ваше хранилище Bunny Storage!")
    except Exception as e:
        print(f"Ошибка при финализации: {e}")

if __name__ == "__main__":
    upload_planet()
