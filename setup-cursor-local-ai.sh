#!/bin/bash

# Скрипт настройки локальной AI модели для Cursor IDE в Docker
# Использует Ollama для запуска локальных моделей, близких к GPT-4/Claude

set -e

# Цвета для вывода
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Определение корня репозитория (ищем .git или работаем из текущей директории)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT=""

# Пытаемся найти корень репозитория (где есть .git или где запущен скрипт)
if [ -d "${SCRIPT_DIR}/../.git" ]; then
    REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
elif [ -f "${SCRIPT_DIR}/../.git" ]; then
    REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
else
    # Если скрипт запущен из корня репозитория
    CURRENT_DIR="$(pwd)"
    if [ -d "${CURRENT_DIR}/.git" ] || [ -f "${CURRENT_DIR}/.git" ]; then
        REPO_ROOT="${CURRENT_DIR}"
    else
        # Используем текущую директорию как корень
        REPO_ROOT="${CURRENT_DIR}"
    fi
fi

# Переходим в корень репозитория
cd "${REPO_ROOT}"

# Константы
OLLAMA_PORT=11434
SETUP_DIR="${SCRIPT_DIR}"  # Папка со скриптом настройки
DOCKER_COMPOSE_TEMPLATE="${SETUP_DIR}/docker-compose.ollama.yml"  # Шаблон в папке setup
DOCKER_COMPOSE_FILE="${REPO_ROOT}/docker-compose.ollama.yml"  # Файл в корне репозитория
VSCODE_DIR="${REPO_ROOT}/.vscode"
SETTINGS_FILE="${VSCODE_DIR}/settings.json"
CURSORRULES_FILE="${REPO_ROOT}/.cursorrules"

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Настройка локальной AI модели для Cursor${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo -e "${BLUE}Корень репозитория:${NC} ${REPO_ROOT}"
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

# Выбор модели
echo ""
echo -e "${YELLOW}Выберите модель (рекомендуется для максимальной близости к GPT-4):${NC}"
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

# Копирование docker-compose файла для Ollama
echo ""
echo -e "${BLUE}Копирование Docker Compose конфигурации...${NC}"

if [ ! -f "${DOCKER_COMPOSE_TEMPLATE}" ]; then
    echo -e "${RED}❌ Шаблон docker-compose.ollama.yml не найден в ${SETUP_DIR}${NC}"
    exit 1
fi

cp "${DOCKER_COMPOSE_TEMPLATE}" "${DOCKER_COMPOSE_FILE}"

echo -e "${GREEN}✓ Docker Compose файл скопирован в корень репозитория${NC}"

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

# Создание директории .vscode если её нет
mkdir -p "${VSCODE_DIR}"

# Создание/обновление settings.json
echo ""
echo -e "${BLUE}Создание конфигурации Cursor...${NC}"

# Проверяем существует ли уже settings.json
if [ -f "${SETTINGS_FILE}" ]; then
    echo -e "${YELLOW}⚠️  Файл ${SETTINGS_FILE} уже существует${NC}"
    read -p "Перезаписать? (y/n): " overwrite
    if [ "$overwrite" != "y" ]; then
        echo -e "${YELLOW}Пропускаем создание settings.json${NC}"
        skip_settings=true
    fi
fi

if [ "$skip_settings" != "true" ]; then
    cat > "${SETTINGS_FILE}" << 'SETTINGS_EOF'
{
  // Настройки для локальной AI модели (NDA проекты)
  // Эти настройки заставляют Cursor использовать только локальные модели

  // Настройка провайдера AI
  "cursor.ai.model": "local",
  "cursor.ai.provider": "ollama",
  "cursor.ai.endpoint": "http://localhost:11434",
  "cursor.ai.modelName": "MODEL_PLACEHOLDER",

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

    # Замена плейсхолдера на реальное имя модели
    if [[ "$OSTYPE" == "darwin"* ]]; then
        # macOS
        sed -i '' "s/MODEL_PLACEHOLDER/${MODEL_NAME}/g" "${SETTINGS_FILE}"
    else
        # Linux
        sed -i "s/MODEL_PLACEHOLDER/${MODEL_NAME}/g" "${SETTINGS_FILE}"
    fi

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

# Создание .gitignore записи (если нужно)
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
echo "4. Для других проектов будут использоваться глобальные настройки"
echo ""
echo -e "${YELLOW}Управление Ollama:${NC}"
echo "  Запуск:   ${DOCKER_COMPOSE_CMD} -f ${DOCKER_COMPOSE_FILE} up -d"
echo "  Остановка: ${DOCKER_COMPOSE_CMD} -f ${DOCKER_COMPOSE_FILE} down"
echo "  Логи:     ${DOCKER_COMPOSE_CMD} -f ${DOCKER_COMPOSE_FILE} logs -f"
echo "  Статус:   ${DOCKER_COMPOSE_CMD} -f ${DOCKER_COMPOSE_FILE} ps"
echo ""
echo -e "${YELLOW}Проверка работы модели:${NC}"
echo "  curl http://localhost:${OLLAMA_PORT}/api/tags"
echo ""
echo -e "${GREEN}Готово! Теперь Cursor будет использовать только локальную модель для этого репозитория.${NC}"

