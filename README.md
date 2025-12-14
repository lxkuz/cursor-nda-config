# Настройка локальной AI модели для Cursor IDE

Эта папка содержит все необходимые файлы для настройки локальной AI модели в Cursor IDE для проектов под NDA.

## Содержимое

- **`setup-cursor-local-ai.sh`** - Основной скрипт автоматической настройки
- **`docker-compose.ollama.yml`** - Шаблон Docker Compose для Ollama
- **`SETUP_LOCAL_AI_README.md`** - Краткая инструкция по использованию скрипта
- **`CURSOR_NDA_SETUP.md`** - Подробное руководство по настройке Cursor для NDA проектов

## Быстрый старт

```bash
# Из корня вашего NDA репозитория
./cursor-local-ai-setup/setup-cursor-local-ai.sh
```

Скрипт автоматически:
1. Запустит Ollama в Docker
2. Скачает выбранную модель
3. Создаст конфигурацию Cursor для использования только локальных моделей

## Документация

- **Быстрая инструкция**: См. `SETUP_LOCAL_AI_README.md`
- **Подробное руководство**: См. `CURSOR_NDA_SETUP.md`

## Использование в других репозиториях

Вы можете скопировать эту папку в любой NDA репозиторий:

```bash
# Скопируйте папку в ваш NDA проект
cp -r cursor-local-ai-setup /path/to/your/nda-repo/

# Запустите скрипт
cd /path/to/your/nda-repo
./cursor-local-ai-setup/setup-cursor-local-ai.sh
```

Скрипт автоматически определит корень репозитория и создаст все необходимые файлы конфигурации.

