#!/bin/bash

# Скрипт настройки Cursor IDE для NDA проектов
# Поддерживает два варианта: локальные модели (Ollama) и корпоративные API

set -e

# Цвета для вывода
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Определение корня репозитория
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT=""

# Пытаемся найти корень репозитория
if [ -d "${SCRIPT_DIR}/../.git" ]; then
    REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
elif [ -f "${SCRIPT_DIR}/../.git" ]; then
    REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
else
    CURRENT_DIR="$(pwd)"
    if [ -d "${CURRENT_DIR}/.git" ] || [ -f "${CURRENT_DIR}/.git" ]; then
        REPO_ROOT="${CURRENT_DIR}"
    else
        REPO_ROOT="${CURRENT_DIR}"
    fi
fi

# Переходим в корень репозитория
cd "${REPO_ROOT}"

# Константы
OLLAMA_PORT=11434
DOCKER_COMPOSE_FILE="${REPO_ROOT}/docker-compose.ollama.yml"
VSCODE_DIR="${REPO_ROOT}/.vscode"
SETTINGS_FILE="${VSCODE_DIR}/settings.json"
CURSORRULES_FILE="${REPO_ROOT}/.cursorrules"
ENV_EXAMPLE_FILE="${REPO_ROOT}/.env.example"
ENV_FILE="${REPO_ROOT}/.env"

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Настройка Cursor IDE для NDA проектов${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo -e "${BLUE}Корень репозитория:${NC} ${REPO_ROOT}"
echo ""

# Выбор типа настройки
echo -e "${YELLOW}Выберите тип настройки:${NC}"
echo "1) Локальные модели (Ollama в Docker) - самый безопасный вариант"
echo "2) Корпоративные API - использование вашего корпоративного API"
echo ""
read -p "Ваш выбор (1-2): " setup_type

case $setup_type in
    1)
        # ============================================
        # НАСТРОЙКА ЛОКАЛЬНЫХ МОДЕЛЕЙ
        # ============================================
        echo ""
        echo -e "${BLUE}Настройка локальных моделей (Ollama)${NC}"
        echo ""

        # Проверка наличия Docker
        if ! command -v docker &> /dev/null; then
            echo -e "${RED}❌ Docker не установлен. Установите Docker: https://www.docker.com/get-started${NC}"
            exit 1
        fi

        if ! command -v docker-compose &> /dev/null && ! docker compose version &> /dev/null; then
            echo -e "${RED}❌ Docker Compose не установлен.${NC}"
            exit 1
        fi

        # Определение команды docker-compose
        if docker compose version &> /dev/null; then
            DOCKER_COMPOSE_CMD="docker compose"
        else
            DOCKER_COMPOSE_CMD="docker-compose"
        fi

        echo -e "${GREEN}✓ Docker найден${NC}"

        # Проверка наличия docker-compose.ollama.yml
        if [ ! -f "${DOCKER_COMPOSE_FILE}" ]; then
            # Пытаемся найти файл рядом со скриптом
            if [ -f "${SCRIPT_DIR}/docker-compose.ollama.yml" ]; then
                echo -e "${YELLOW}Копирование docker-compose.ollama.yml в корень репозитория...${NC}"
                cp "${SCRIPT_DIR}/docker-compose.ollama.yml" "${DOCKER_COMPOSE_FILE}"
                echo -e "${GREEN}✓ Файл скопирован${NC}"
            else
                echo -e "${RED}❌ Файл docker-compose.ollama.yml не найден${NC}"
                echo "   Убедитесь, что файл скопирован в репозиторий или находится рядом со скриптом"
                exit 1
            fi
        fi

        # Выбор модели
        echo ""
        echo -e "${YELLOW}Выберите модель:${NC}"
        echo "1) llama3.1:8b        - Хороший баланс (~4.7GB, быстрая)"
        echo "2) llama3.1:70b       - Максимальная мощность (~40GB, медленная)"
        echo "3) deepseek-coder:6.7b - Отлично для кода (~3.8GB, специализированная)"
        echo "4) qwen2.5:7b         - Хорошая альтернатива (~4.4GB)"
        echo "5) mistral:7b         - Быстрая и эффективная (~4.1GB)"
        echo "6) Ввести свою модель вручную"

        read -p "Ваш выбор (1-6): " model_choice

        case $model_choice in
            1)
                MODEL_NAME="llama3.1:8b"
                ;;
            2)
                MODEL_NAME="llama3.1:70b"
                echo -e "${YELLOW}⚠️  Внимание: эта модель требует ~40GB свободного места и много RAM${NC}"
                ;;
            3)
                MODEL_NAME="deepseek-coder:6.7b"
                ;;
            4)
                MODEL_NAME="qwen2.5:7b"
                ;;
            5)
                MODEL_NAME="mistral:7b"
                ;;
            6)
                read -p "Введите название модели (например, llama3.1:8b): " MODEL_NAME
                ;;
            *)
                echo -e "${YELLOW}Используется модель по умолчанию: llama3.1:8b${NC}"
                MODEL_NAME="llama3.1:8b"
                ;;
        esac

        echo ""
        echo -e "${GREEN}Выбрана модель: ${MODEL_NAME}${NC}"

        # Запуск Ollama в Docker
        echo ""
        echo -e "${BLUE}Запуск Ollama в Docker...${NC}"

        ${DOCKER_COMPOSE_CMD} -f "${DOCKER_COMPOSE_FILE}" up -d

        # Ожидание запуска Ollama
        echo -e "${YELLOW}Ожидание запуска Ollama...${NC}"
        sleep 5

        # Проверка что Ollama запущен
        max_attempts=30
        attempt=0
        while [ $attempt -lt $max_attempts ]; do
            if curl -s http://localhost:${OLLAMA_PORT}/api/tags > /dev/null 2>&1; then
                echo -e "${GREEN}✓ Ollama запущен и готов${NC}"
                break
            fi
            attempt=$((attempt + 1))
            echo -e "${YELLOW}Попытка $attempt/$max_attempts...${NC}"
            sleep 2
        done

        if [ $attempt -eq $max_attempts ]; then
            echo -e "${RED}❌ Не удалось подключиться к Ollama. Проверьте логи:${NC}"
            echo "   ${DOCKER_COMPOSE_CMD} -f ${DOCKER_COMPOSE_FILE} logs"
            exit 1
        fi

        # Скачивание модели
        echo ""
        echo -e "${BLUE}Скачивание модели ${MODEL_NAME}...${NC}"
        echo -e "${YELLOW}Это может занять некоторое время в зависимости от размера модели...${NC}"

        docker exec cursor-ollama ollama pull "${MODEL_NAME}"

        if [ $? -eq 0 ]; then
            echo -e "${GREEN}✓ Модель ${MODEL_NAME} успешно скачана${NC}"
        else
            echo -e "${RED}❌ Ошибка при скачивании модели${NC}"
            exit 1
        fi

        # Создание директории .vscode
        mkdir -p "${VSCODE_DIR}"

        # Создание settings.json
        echo ""
        echo -e "${BLUE}Создание конфигурации Cursor...${NC}"

        if [ -f "${SETTINGS_FILE}" ]; then
            echo -e "${YELLOW}⚠️  Файл ${SETTINGS_FILE} уже существует${NC}"
            read -p "Перезаписать? (y/n): " overwrite
            if [ "$overwrite" != "y" ]; then
                skip_settings=true
            fi
        fi

        if [ "$skip_settings" != "true" ]; then
            cat > "${SETTINGS_FILE}" << SETTINGS_EOF
{
  // Настройки для локальной AI модели (NDA проекты)
  // Эти настройки заставляют Cursor использовать только локальные модели

  // Настройка провайдера AI
  "cursor.ai.model": "local",
  "cursor.ai.provider": "ollama",
  "cursor.ai.endpoint": "http://localhost:11434",
  "cursor.ai.modelName": "${MODEL_NAME}",

  // Отключение отправки данных
  "cursor.privacy.telemetry": false,
  "cursor.privacy.shareData": false,
  "cursor.privacy.allowDataSharing": false,
  "cursor.privacy.enableDataSharing": false,

  // Дополнительные настройки безопасности
  "cursor.ai.useLocalModels": true,
  "cursor.ai.disableCloudModels": true
}
SETTINGS_EOF
            echo -e "${GREEN}✓ Файл ${SETTINGS_FILE} создан${NC}"
        fi

        # Создание .cursorrules
        echo ""
        if [ -f "${CURSORRULES_FILE}" ]; then
            echo -e "${YELLOW}⚠️  Файл ${CURSORRULES_FILE} уже существует${NC}"
            read -p "Добавить NDA настройки в начало файла? (y/n): " append_rules
            if [ "$append_rules" = "y" ]; then
                {
                    echo "# =========================================="
                    echo "# NDA PROJECT - LOCAL MODELS ONLY"
                    echo "# =========================================="
                    echo "#"
                    echo "# Этот проект находится под NDA."
                    echo "# ВСЕ взаимодействия с AI должны использовать ТОЛЬКО локальные модели."
                    echo "# НЕ отправляйте код, вопросы или данные на внешние серверы."
                    echo "#"
                    echo "# Используемая модель: ${MODEL_NAME}"
                    echo "# Endpoint: http://localhost:${OLLAMA_PORT}"
                    echo "#"
                    echo "# =========================================="
                    echo ""
                    cat "${CURSORRULES_FILE}"
                } > "${CURSORRULES_FILE}.tmp"
                mv "${CURSORRULES_FILE}.tmp" "${CURSORRULES_FILE}"
                echo -e "${GREEN}✓ ${CURSORRULES_FILE} обновлен${NC}"
            fi
        else
            cat > "${CURSORRULES_FILE}" << CURSORRULES_EOF
# ==========================================
# NDA PROJECT - LOCAL MODELS ONLY
# ==========================================
#
# Этот проект находится под NDA.
# ВСЕ взаимодействия с AI должны использовать ТОЛЬКО локальные модели.
# НЕ отправляйте код, вопросы или данные на внешние серверы.
#
# Используемая модель: ${MODEL_NAME}
# Endpoint: http://localhost:${OLLAMA_PORT}
#
# ==========================================
CURSORRULES_EOF
            echo -e "${GREEN}✓ Файл ${CURSORRULES_FILE} создан${NC}"
        fi

        # Тестирование подключения
        echo ""
        echo -e "${BLUE}Тестирование подключения к модели...${NC}"

        test_response=$(curl -s -X POST http://localhost:${OLLAMA_PORT}/api/generate \
          -H "Content-Type: application/json" \
          -d "{
            \"model\": \"${MODEL_NAME}\",
            \"prompt\": \"Say 'OK' if you can hear me.\",
            \"stream\": false
          }" 2>/dev/null)

        if echo "$test_response" | grep -q "OK\|ok"; then
            echo -e "${GREEN}✓ Модель отвечает корректно${NC}"
        else
            echo -e "${YELLOW}⚠️  Не удалось получить ответ от модели, но это может быть нормально${NC}"
            echo "   Проверьте вручную: curl http://localhost:${OLLAMA_PORT}/api/tags"
        fi

        # Создание .gitignore записи
        if [ -f "${REPO_ROOT}/.gitignore" ]; then
            if ! grep -q "ollama_data" "${REPO_ROOT}/.gitignore" 2>/dev/null; then
                echo "" >> "${REPO_ROOT}/.gitignore"
                echo "# Ollama Docker volumes" >> "${REPO_ROOT}/.gitignore"
                echo "ollama_data/" >> "${REPO_ROOT}/.gitignore"
            fi
        fi

        # Финальная информация
        echo ""
        echo -e "${GREEN}========================================${NC}"
        echo -e "${GREEN}✓ Настройка завершена успешно!${NC}"
        echo -e "${GREEN}========================================${NC}"
        echo ""
        echo -e "${BLUE}Созданные файлы:${NC}"
        echo "  • ${DOCKER_COMPOSE_FILE} - Docker Compose конфигурация"
        echo "  • ${SETTINGS_FILE} - Настройки Cursor для этого репозитория"
        echo "  • ${CURSORRULES_FILE} - Правила для AI ассистента"
        echo ""
        echo -e "${BLUE}Используемая модель:${NC} ${MODEL_NAME}"
        echo -e "${BLUE}Endpoint:${NC} http://localhost:${OLLAMA_PORT}"
        echo ""
        echo -e "${YELLOW}Следующие шаги:${NC}"
        echo "1. Перезапустите Cursor IDE (если он открыт)"
        echo "2. Откройте этот репозиторий в Cursor"
        echo "3. Cursor автоматически использует локальную модель для этого проекта"
        echo ""
        echo -e "${YELLOW}Управление Ollama:${NC}"
        echo "  Запуск:   ${DOCKER_COMPOSE_CMD} -f ${DOCKER_COMPOSE_FILE} up -d"
        echo "  Остановка: ${DOCKER_COMPOSE_CMD} -f ${DOCKER_COMPOSE_FILE} down"
        echo "  Логи:     ${DOCKER_COMPOSE_CMD} -f ${DOCKER_COMPOSE_FILE} logs -f"
        echo "  Статус:   ${DOCKER_COMPOSE_CMD} -f ${DOCKER_COMPOSE_FILE} ps"
        echo ""
        echo -e "${GREEN}Готово! Теперь Cursor будет использовать только локальную модель для этого репозитория.${NC}"
        ;;

    2)
        # ============================================
        # НАСТРОЙКА КОРПОРАТИВНЫХ API
        # ============================================
        echo ""
        echo -e "${BLUE}Настройка корпоративных API${NC}"
        echo ""

        # Выбор формата API
        echo -e "${YELLOW}Формат API:${NC}"
        echo "1) OpenAI-совместимый"
        echo "2) Anthropic-совместимый"
        echo "3) Кастомный (укажите вручную)"
        read -p "Ваш выбор (1-3): " api_format_choice

        case $api_format_choice in
            1)
                API_PROVIDER="openai"
                API_BASE_DEFAULT="/v1"
                ;;
            2)
                API_PROVIDER="anthropic"
                API_BASE_DEFAULT="/v1"
                ;;
            3)
                API_PROVIDER="custom"
                API_BASE_DEFAULT=""
                ;;
            *)
                echo -e "${YELLOW}Используется OpenAI-совместимый формат${NC}"
                API_PROVIDER="openai"
                API_BASE_DEFAULT="/v1"
                ;;
        esac

        # Ввод endpoint
        echo ""
        read -p "API Endpoint (например, https://api.example.com): " API_ENDPOINT
        if [ -z "$API_ENDPOINT" ]; then
            echo -e "${RED}❌ API Endpoint обязателен!${NC}"
            exit 1
        fi

        # Добавление базового пути если нужно
        if [ -n "$API_BASE_DEFAULT" ] && [[ ! "$API_ENDPOINT" == *"/v1"* ]]; then
            API_ENDPOINT="${API_ENDPOINT}${API_BASE_DEFAULT}"
        fi

        # Ввод API ключа
        echo ""
        read -sp "API Key (ввод скрыт): " API_KEY
        echo ""
        if [ -z "$API_KEY" ]; then
            echo -e "${RED}❌ API Key обязателен!${NC}"
            exit 1
        fi

        # Ввод названия модели
        echo ""
        read -p "Название модели (например, qwen2.5-coder:14b): " MODEL_NAME
        if [ -z "$MODEL_NAME" ]; then
            echo -e "${YELLOW}⚠️  Модель не указана, будет использовано значение по умолчанию${NC}"
            MODEL_NAME="qwen2.5-coder:14b"
        fi

        # Создание директории .vscode
        mkdir -p "${VSCODE_DIR}"

        # Создание settings.json
        echo ""
        echo -e "${BLUE}Создание конфигурации Cursor...${NC}"

        if [ -f "${SETTINGS_FILE}" ]; then
            echo -e "${YELLOW}⚠️  Файл ${SETTINGS_FILE} уже существует${NC}"
            read -p "Перезаписать? (y/n): " overwrite
            if [ "$overwrite" != "y" ]; then
                skip_settings=true
            fi
        fi

        if [ "$skip_settings" != "true" ]; then
            cat > "${SETTINGS_FILE}" << SETTINGS_EOF
{
  // Настройки для корпоративной AI модели (NDA проекты)
  // ВНИМАНИЕ: Эти настройки могут быть переопределены глобальными настройками Cursor
  // Для максимальной безопасности используйте также Firewall блокировку

  // Настройка провайдера AI - использование корпоративного API
  "cursor.ai.provider": "${API_PROVIDER}",
  "cursor.ai.apiKey": "${API_KEY}",
  "cursor.ai.apiBase": "${API_ENDPOINT}",
  "cursor.ai.model": "${MODEL_NAME}",

  // Отключение отправки данных в Cursor
  "cursor.privacy.telemetry": false,
  "cursor.privacy.shareData": false,
  "cursor.privacy.allowDataSharing": false,
  "cursor.privacy.enableDataSharing": false,

  // Принудительное использование только этого API
  "cursor.ai.useCustomAPI": true,
  "cursor.ai.disableDefaultModels": true,

  // Отключение автоматической индексации
  "cursor.indexing.enabled": false,
  "cursor.indexing.autoIndex": false
}
SETTINGS_EOF
            echo -e "${GREEN}✓ Файл ${SETTINGS_FILE} создан${NC}"
        fi

        # Создание .cursorrules
        echo ""
        echo -e "${BLUE}Создание .cursorrules...${NC}"

        if [ -f "${CURSORRULES_FILE}" ]; then
            echo -e "${YELLOW}⚠️  Файл ${CURSORRULES_FILE} уже существует${NC}"
            read -p "Добавить NDA настройки в начало файла? (y/n): " append_rules
            if [ "$append_rules" = "y" ]; then
                {
                    echo "# =========================================="
                    echo "# NDA PROJECT - CORPORATE MODELS ONLY"
                    echo "# =========================================="
                    echo "#"
                    echo "# Этот проект находится под NDA."
                    echo "# ВСЕ взаимодействия с AI должны использовать ТОЛЬКО корпоративные модели."
                    echo "# НЕ отправляйте код, вопросы или данные на внешние серверы (кроме корпоративного API)."
                    echo "#"
                    echo "# Используемая модель: ${MODEL_NAME}"
                    echo "# API Endpoint: ${API_ENDPOINT}"
                    echo "# Provider: ${API_PROVIDER}"
                    echo "#"
                    echo "# =========================================="
                    echo ""
                    cat "${CURSORRULES_FILE}"
                } > "${CURSORRULES_FILE}.tmp"
                mv "${CURSORRULES_FILE}.tmp" "${CURSORRULES_FILE}"
                echo -e "${GREEN}✓ ${CURSORRULES_FILE} обновлен${NC}"
            fi
        else
            cat > "${CURSORRULES_FILE}" << CURSORRULES_EOF
# ==========================================
# NDA PROJECT - CORPORATE MODELS ONLY
# ==========================================
#
# Этот проект находится под NDA.
# ВСЕ взаимодействия с AI должны использовать ТОЛЬКО корпоративные модели.
# НЕ отправляйте код, вопросы или данные на внешние серверы (кроме корпоративного API).
#
# Используемая модель: ${MODEL_NAME}
# API Endpoint: ${API_ENDPOINT}
# Provider: ${API_PROVIDER}
#
# ==========================================
CURSORRULES_EOF
            echo -e "${GREEN}✓ Файл ${CURSORRULES_FILE} создан${NC}"
        fi

        # Создание .env.example
        echo ""
        echo -e "${BLUE}Создание .env.example...${NC}"

        cat > "${ENV_EXAMPLE_FILE}" << ENV_EXAMPLE_EOF
# Cursor AI Configuration for NDA Projects
# Скопируйте этот файл в .env и заполните реальными значениями
# НЕ коммитьте .env в git!

CURSOR_API_KEY=your_api_key_here
CURSOR_API_ENDPOINT=${API_ENDPOINT}
CURSOR_MODEL=${MODEL_NAME}
CURSOR_API_PROVIDER=${API_PROVIDER}
ENV_EXAMPLE_EOF

        echo -e "${GREEN}✓ Файл ${ENV_EXAMPLE_FILE} создан${NC}"

        # Создание .env (если не существует)
        if [ ! -f "${ENV_FILE}" ]; then
            echo ""
            echo -e "${BLUE}Создание .env...${NC}"
            cp "${ENV_EXAMPLE_FILE}" "${ENV_FILE}"

            # Замена плейсхолдеров на реальные значения
            if [[ "$OSTYPE" == "darwin"* ]]; then
                sed -i '' "s/your_api_key_here/${API_KEY}/g" "${ENV_FILE}"
            else
                sed -i "s/your_api_key_here/${API_KEY}/g" "${ENV_FILE}"
            fi

            echo -e "${GREEN}✓ Файл ${ENV_FILE} создан${NC}"
        else
            echo -e "${YELLOW}⚠️  Файл ${ENV_FILE} уже существует, пропускаем создание${NC}"
        fi

        # Проверка .gitignore
        if [ -f "${REPO_ROOT}/.gitignore" ]; then
            if ! grep -q "^\.env$" "${REPO_ROOT}/.gitignore" 2>/dev/null; then
                echo "" >> "${REPO_ROOT}/.gitignore"
                echo "# Cursor AI API keys (NDA projects)" >> "${REPO_ROOT}/.gitignore"
                echo ".env" >> "${REPO_ROOT}/.gitignore"
                echo -e "${GREEN}✓ Добавлен .env в .gitignore${NC}"
            fi
        else
            echo -e "${YELLOW}⚠️  Файл .gitignore не найден, создайте его вручную и добавьте .env${NC}"
        fi

        # Финальная информация
        echo ""
        echo -e "${GREEN}========================================${NC}"
        echo -e "${GREEN}✓ Настройка завершена успешно!${NC}"
        echo -e "${GREEN}========================================${NC}"
        echo ""
        echo -e "${BLUE}Созданные файлы:${NC}"
        echo "  • ${SETTINGS_FILE} - Настройки Cursor для этого репозитория"
        echo "  • ${CURSORRULES_FILE} - Правила для AI ассистента"
        echo "  • ${ENV_EXAMPLE_FILE} - Шаблон для API ключей"
        echo "  • ${ENV_FILE} - Ваши API ключи (не коммитится!)"
        echo ""
        echo -e "${BLUE}Используемая модель:${NC} ${MODEL_NAME}"
        echo -e "${BLUE}API Endpoint:${NC} ${API_ENDPOINT}"
        echo -e "${BLUE}Provider:${NC} ${API_PROVIDER}"
        echo ""
        echo -e "${YELLOW}Следующие шаги:${NC}"
        echo "1. Перезапустите Cursor IDE (если он открыт)"
        echo "2. Проверьте глобальные настройки Cursor:"
        echo "   - Settings → Features → AI → Model Provider = ${API_PROVIDER}"
        echo "   - Settings → Features → AI → API Endpoint = ${API_ENDPOINT}"
        echo "   - Settings → General → Privacy Mode = ON"
        echo "3. Проверьте работу:"
        echo "   - Сделайте тестовый запрос к AI в Cursor"
        echo "   - Проверьте мониторинг сети: lsof -i -P | grep -i cursor"
        echo "   - Должны видеть соединения только с ${API_ENDPOINT}"
        echo ""
        echo -e "${GREEN}Готово! Теперь Cursor будет использовать только ваш корпоративный API.${NC}"
        ;;

    *)
        echo -e "${RED}❌ Неверный выбор${NC}"
        exit 1
        ;;
esac
