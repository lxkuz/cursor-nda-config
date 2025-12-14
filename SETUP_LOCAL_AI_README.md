# Быстрая настройка локальной AI модели для Cursor

## Что делает скрипт

Скрипт `setup-cursor-local-ai.sh` автоматически:
1. ✅ Запускает Ollama в Docker контейнере
2. ✅ Скачивает выбранную модель (близкую к GPT-4)
3. ✅ Создает конфигурацию Cursor для использования только локальных моделей
4. ✅ Настраивает проект как NDA-безопасный

## Быстрый старт

```bash
# Из папки cursor-local-ai-setup или из корня репозитория
./cursor-local-ai-setup/setup-cursor-local-ai.sh

# Или из корня репозитория
cd /path/to/your/nda-repo
./cursor-local-ai-setup/setup-cursor-local-ai.sh
```

Скрипт предложит выбрать модель. Рекомендации:
- **Для большинства случаев**: `llama3.1:8b` (баланс скорости и качества)
- **Для максимального качества**: `llama3.1:70b` (требует много RAM и места)
- **Для работы с кодом**: `deepseek-coder:6.7b` (специализированная модель)

## Что создается

После выполнения скрипта в репозитории появятся:

1. **`docker-compose.ollama.yml`** - конфигурация Docker для Ollama (в корне репозитория)
2. **`.vscode/settings.json`** - настройки Cursor (использование только локальных моделей)
3. **`.cursorrules`** - правила для AI ассистента (NDA напоминания)

## Как это работает

- **Для этого репозитория**: Cursor будет использовать только локальную модель из Docker
- **Для других репозиториев**: Будут использоваться ваши глобальные настройки Cursor

## Управление

```bash
# Запуск Ollama
docker compose -f docker-compose.ollama.yml up -d

# Остановка
docker compose -f docker-compose.ollama.yml down

# Просмотр логов
docker compose -f docker-compose.ollama.yml logs -f

# Проверка статуса
docker compose -f docker-compose.ollama.yml ps
```

## Проверка работы

```bash
# Проверить доступные модели
curl http://localhost:11434/api/tags

# Тестовый запрос
curl http://localhost:11434/api/generate -d '{
  "model": "llama3.1:8b",
  "prompt": "Hello",
  "stream": false
}'
```

## Требования

- Docker и Docker Compose
- ~5-40GB свободного места (в зависимости от модели)
- 8GB+ RAM (рекомендуется 16GB+)

## Важно

⚠️ После настройки **перезапустите Cursor IDE**, чтобы настройки вступили в силу.

⚠️ Убедитесь, что Ollama запущен (`docker compose -f docker-compose.ollama.yml up -d`) перед использованием Cursor в этом репозитории.

