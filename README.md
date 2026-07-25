# GameCatch 🎮📍

**GameCatch** — это мобильная/веб-игра (Flutter + FastAPI/Supabase + YOLO11) с механизмом распознавания объектов/животных в реальном времени через камеру, картами и внутренним веб-редактором дизайна UI/ассетов.

---

## 🏗️ Архитектура Проекта

```text
GameCatch/
├── frontend/               # Мобильное/веб-приложение игры (Flutter / Dart)
│   ├── lib/                # Основной код игры, экраны и UI-компоненты
│   ├── assets/             # Игровые ассеты, модели нейросетей (YOLO/TFLite)
│   └── pubspec.yaml        # Зависимости Flutter
├── backend/                # Игровой сервер и API (Python / FastAPI / Supabase)
│   ├── app/                # Эндпоинты API, логика авторизации, работы с картой и базой
│   ├── export_yolo11n.py   # Экспорт и оптимизация моделей нейросетей
│   └── requirements.txt    # Зависимости Python
├── design_editor/          # Вспомогательный веб-инструмент генерации UI & Style Consistency (Vite + React + TS)
│   ├── src/                # Компоненты редактора, пресеты стилей, интеграция с KIE API
│   └── package.json        # Зависимости React/Vite
├── MD/ / problems/         # Документация и технические решения
└── README.md               # Главный файл документации
```

---

## 🎮 1. Игровой Клиент (`frontend/`)

Мобильный клиент разработан на **Flutter**:
- **Камера и AI-детект**: Интеграция `camera` и `ultralytics_yolo` для офлайн/онлайн детекции объектов (животных/целей) прямо на устройстве.
- **Интерфейс**: Экраны взаимодействия, карта, профиль игрока и инвентарь.

### Запуск клиента:
```bash
cd frontend
flutter pub get
flutter run
```

---

## ⚙️ 2. Игровой Бэкенд (`backend/`)

Серверная часть построена на **FastAPI** и **Supabase**:
- **API**: Авторизация, синхронизация прогресса, работа с векторными картами (`pmtiles`) и базой данных.
- **AI/ML**: Скрипты экспорта моделей YOLO11n (`onnx`, `tflite`) для детектора.

### Запуск бэкенда:
```bash
cd backend
python -m venv .venv
# Активация venv (.venv\Scripts\activate на Windows)
pip install -r requirements.txt
uvicorn app.main:app --reload
```

---

## 🎨 3. Вспомогательный UI-Редактор (`design_editor/`)

Автономный веб-инструмент для дизайнера и разработчиков:
- **Генератор UI-ассетов**: Настройка стилевых пресетов (`Inky Lineart`, `Pixel Art`), нарезка сетки (`3x3`, `5x5`) и экспорт спрайтов.
- **Стек**: React 18, Vite, TypeScript, Lucide Icons, KIE API Service.

### Запуск редактора:
```bash
cd design_editor
npm install
npm run dev
```

---

## 🤖 Подсказка для ИИ-агентов (AI Agent Context)

> **Контекст для AI-ассистентов (Cursor, Windsurf, Claude Code, Antigravity и др.):**
> 
> - **Основной фокус**: Разработка игры **GameCatch** (Flutter-клиент в `frontend/` и FastAPI-бэкенд в `backend/`).
> - **UI & Графика**: При работе над UI игры проверяйте компоненты во `frontend/lib` и используйте `design_editor/` для быстрого прототипирования и генерации иконок/ассетов.
> - **Кодстайл**:
>   - Flutter: Стандартные правила Dart linting (`analysis_options.yaml`).
>   - Backend: Pydantic v2 + FastAPI typings.
>   - Design Editor: React Functional Components + TypeScript. Избегайте множественных экспортов нестандартных объектов из файлов компонентов во избежание проблем с Vite HMR Fast Refresh.

---

## 🤝 Ветвление и Совместная работа (Git Flow)

1. **Главная ветка**: `main` (стабильный релиз).
2. **Фича-ветки**:
   - `feature/game-ui` — доработка игрового интерфейса Flutter.
   - `feature/backend-api` — эндпоинты бэкенда.
   - `feature/design-editor` — улучшения веб-редактора.
3. **Commit message**: Используйте понятно сформулированные сообщения (например, `feat(ui): add catch animation`, `fix(backend): resolve pmtiles caching issue`).
