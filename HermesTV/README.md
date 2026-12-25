# Hermes TV

Нативное приложение для Apple TV (tvOS 17.0+, SwiftUI, Swift 5) — тонкий клиент для общения с Hermes Agent на домашнем сервере (`ws://192.168.1.88:8787/ws`).

Используются только системные фреймворки: `SwiftUI`, `Foundation`, `AVFoundation`/`AVFAudio`, `Combine`. Сторонних библиотек и SPM-пакетов нет.

## Состав файлов

| Файл | Назначение |
|---|---|
| `HermesTVApp.swift` | Точка входа `@main`, тёмная тема, отслеживание `scenePhase`. |
| `Config.swift` | Константы по умолчанию (`ws://192.168.1.88:8787/ws`, `device.id = hermes-tv`, `user = {id: hermes-tv, name: Арсен}`, `platform = tvos`, `app_version = 1.0.0`), таймауты, бэкофф, ключи `UserDefaults`, 4 быстрые команды. |
| `Secrets.swift` | `Secrets.wsToken` (в репозитории пустая строка; в CI подставляется из секрета `HERMES_WS_TOKEN`). Токен не логируется. |
| `Models.swift` | Модели `ChatMessage`, `MessageRole`, `MessageChunk`, `IncomingMessageFrame`, `PromptCard`, `PromptKind`, `PromptOption`, `PromptOptionStyle`, `ReadyInfo`, `ConnectionState`, `AvatarState`, `QuickCommand`. |
| `Theme.swift` | Палитра тёмной темы, типографика под 10-foot UI и стиль кнопок `HermesButtonStyle` с поддержкой фокуса Siri Remote. |
| `HistoryStore.swift` | Загрузка, сохранение (атомарно, последние 100 сообщений) и очистка `Application Support/HermesTV/history.json`. |
| `SpeechService.swift` | Обёртка над `AVSpeechSynthesizer` (`ru-RU`) и настройкой `AVAudioSession` (`.playback`, `.spokenAudio`). |
| `HermesClient.swift` | WebSocket-клиент на `URLSessionWebSocketTask`: рукопожатие `hello`/`ready` (токен только в `hello`, без `?token=` в URL), цикл приёма, `ping` каждые 20 с, watchdog 45 с, таймаут `ready` 15 с, автопереподключение `0.5 → 1 → 2 → 4 → 8 → 15` с, обработка кода закрытия `1008`. |
| `ChatViewModel.swift` | Состояние экрана, лента сообщений, склейка чанков по `id`/`chunk.index`, правки `edit:true`, карточки `prompt`, режим «Свой ответ» для `clarify`, настройки, история и управление озвучкой. |
| `ContentView.swift` | Главный экран чата: шапка со статусом связи и кнопкой настроек, строка состояния агента, лента сообщений с автопрокруткой, панель из 4 быстрых команд, поле ввода (поддержка системной диктовки Siri Remote) и модальные оверлеи. |
| `MessageBubble.swift` | Пузыри сообщений пользователя, ассистента (с индикатором незавершённого ответа) и ошибок, с фокусом Siri Remote для прокрутки. |
| `PromptCardView.swift` | Модальная затемнённая карточка шириной до 1000 pt с `command`, `description`, таймером, кнопками вариантов и кнопкой «Свой ответ» для `clarify`. |
| `SettingsView.swift` | Настройки адреса сервера, токена (`TextField`), переключатель «Озвучивать ответы», кнопки «Переподключиться», «Очистить историю», «Закрыть» и блок диагностики (без вывода токена). |
| `Info.plist` | Параметры бандла tvOS, `CFBundleDisplayName = Hermes TV`, `NSLocalNetworkUsageDescription`, `NSAppTransportSecurity` (`NSAllowsLocalNetworking`, `NSAllowsArbitraryLoads`), тёмный стиль интерфейса. |
| `Assets.xcassets/` | Копии `AppIcon.appiconset` и `AccentColor.colorset` без изменений. |

## Используемые кадры протокола

### Клиент → сервер

| Кадр | Поля | Когда отправляется |
|---|---|---|
| `hello` | `t`, `token`, `device`, `user` | Один раз первым кадром после открытия WebSocket |
| `text` | `t`, `id`, `text` | Отправка сообщения пользователя (≤ `max_text_chars`, по умолчанию 12 000) |
| `prompt` | `t`, `prompt_id`, `option_id` или `text` | Ответ на карточку подтверждения/вопроса; «Свой ответ» для `clarify` уходит с `text` |
| `ping` | `t`, `ts` | Каждые 20 секунд после `ready` |
| `typing` | `t` | При вводе текста (с ограничением частоты раз в 3 с) |

### Сервер → клиент

| Кадр | Поля | Обработка |
|---|---|---|
| `ready` | `v`, `session`, `device`, `capabilities.max_text_chars` | Переход в «на связи», сброс счётчика переподключения, запуск `ping`/watchdog |
| `message` | `id`, `text`, `chunk{index,total}`, `final`, `edit?` | Склейка чанков по `id` и `chunk.index`, замена текста при `edit:true`, сохранение истории, озвучка финального ответа |
| `prompt` | `id`, `kind`, `text`, `options[{id,label,style}]`, `command?`, `description?`, `session`, `timeout_seconds` | Открытие модальной карточки поверх чата |
| `prompt_done` | `id`, `option_id?`, `expired?` | Закрытие карточки; при `expired:true` — уведомление «Время ожидания истекло» |
| `avatar` | `state` | Индикатор состояния (`idle`/`thinking`/`speaking`) |
| `typing` | `stop?` | Индикатор «Hermes печатает…»; при `stop:true` скрывается сразу |
| `pong` | `ts` | Обновление времени последнего ответа сервера в диагностике |
| `error` | `code`, `message`, `fatal` | Отображение пузыря ошибки; при `auth_failed`/`forbidden`/закрытии `1008` — остановка переподключений и открытие настроек |

### Игнорируемые кадры

Кадры `media`, `commands`, `models`, `deliver`, `discover`, а также любые неизвестные значения `t` принимаются без ошибок и игнорируются без разрыва соединения.

## Что осталось непроверенным

На MacBook не установлен Xcode, поэтому следующее не выполнялось локально и подлежит проверке в GitHub Actions и на реальном Apple TV:

1. Компиляция проекта (`XcodeGen` → `xcodebuild -sdk appletvos`) и отсутствие предупреждений/ошибок компилятора на tvOS 17.0+.
2. Работа фокуса Siri Remote на всех экранах (прокрутка ленты, быстрые команды, возврат фокуса в `TextField` после отправки и закрытия карточек/настроек, кнопка Menu).
3. Русская диктовка с Siri Remote в `TextField` и поведение поля токена в настройках.
4. Озвучка ответов `AVSpeechSynthesizer` с голосом `ru-RU` на реальном Apple TV (включая остановку при новом сообщении/карточке).
5. Живая интеграция с сервером `ws://192.168.1.88:8787/ws`: рукопожатие `hello`/`ready`, многочастные `message`, стриминг-правки `edit:true`, карточки `exec_approval` / `slash_confirm` / `clarify` (включая «Свой ответ» и `prompt_done.expired`).
6. Переподключение после обрыва сети, уход/возврат из фонового режима (`scenePhase`), ошибка авторизации (`1008` / `auth_failed` / `forbidden`).
7. Сохранение и восстановление `history.json` после перезапуска приложения и работа кнопки «Очистить историю».
