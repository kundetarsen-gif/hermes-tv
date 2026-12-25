# Hermes TV

Нативное tvOS-приложение (Apple TV, tvOS 17+) — тонкий клиент для общения с Hermes Agent на домашнем сервере по WebSocket.

- **Экран чата**: лента сообщений, русская диктовка с Siri Remote, 4 быстрые команды, озвучка ответов, карточки подтверждений/уточнений.
- **Сервер**: Hermes Mobile Adapter (`hermes-mobile`), `ws://192.168.1.88:8787/ws`. Токен в репозиторий не входит; в CI подставляется из GitHub Actions secret `HERMES_WS_TOKEN` в `HermesTV/Secrets.swift`. Если секрет не задан, токен вводится в настройках приложения на Apple TV.
- **Сборка**: GitHub Actions (`.github/workflows/build.yml`): XcodeGen → xcodebuild (tvOS, Release, unsigned) → `HermesTV-unsigned.ipa`. Артефакт `HermesTV-unsigned-ipa`.
- **Установка**: unsigned IPA подписывается и ставится на Apple TV через Sidelight на MacBook.

Структура: код приложения — `HermesTV/`, спецификация XcodeGen — `project.yml`.

Подробности протокола и экранов — в `HermesTV/README.md`.
