# DV01 Calc

DV01 Calc — веб-приложение для расчёта риск-метрики DV01 по облигациям Московской биржи. Пользователь собирает
сценарии из гипотетических сделок (облигация по ISIN и размер позиции), а приложение считает, на сколько рублей
изменится стоимость позиций при росте доходности на 1 базисный пункт (0,01 %). Рыночные данные (цены, доходности,
купоны, курсы валют) берутся с MOEX ISS.

Этот репозиторий — документация и развёртывание: схемы архитектуры и баз данных, `docker-compose.yaml`, с которым
работает весь проект, и `seed.sh` с начальными данными. Код каждого сервиса лежит в своём репозитории группы
[team-anonyms/dv01-calculation-module](https://gitlab.com/team-anonyms/dv01-calculation-module).

## Репозитории

| Репозиторий | Что делает | Порт на сервере |
|---|---|---|
| [frontend](https://gitlab.com/team-anonyms/dv01-calculation-module/frontend) | React-приложение: сценарии, расчёты, рыночные данные, аккаунт и администрирование | 8095 |
| [api-gateway](https://gitlab.com/team-anonyms/dv01-calculation-module/api-gateway) | Единая точка входа: проверяет сессию и передаёт запросы сервисам | 8090 |
| [auth-service](https://gitlab.com/team-anonyms/dv01-calculation-module/auth-service) | Пользователи, роли, вход и сессии, разрешённые для регистрации email | 8091 |
| [risk-service](https://gitlab.com/team-anonyms/dv01-calculation-module/risk-service) | Сценарии, гипотетические сделки и расчёт DV01 | 8092 |
| [parsing-service](https://gitlab.com/team-anonyms/dv01-calculation-module/parsing-service) | Снимки рыночных данных MOEX для расчётов | 8093 |
| documentation | Этот репозиторий | — |

## Архитектура

![Архитектура](images/project-architecture.png)

- Пользователь работает с **frontend**, а тот обращается только к **API gateway** (`/api/v1/...`).
- **API gateway** находит сессию по cookie `session` в Redis сервиса авторизации, передаёт ID пользователя в заголовке
  `X-User-Id` и отправляет запрос нужному сервису по таблице маршрутов из своего README.
- **Auth service** регистрирует пользователей, создаёт сессии (в PostgreSQL и в Redis) и хранит список email, с
  которыми разрешена регистрация.
- **Risk service** хранит сценарии, сделки и результаты расчётов в PostgreSQL. Рыночные данные для расчёта он
  запрашивает через Kafka и кэширует полученные снимки в своём Redis до конца дня.
- **Parsing service** получает запросы из Kafka, снимает данные облигаций и курсы валют с MOEX ISS (Market data
  provider на схеме), сохраняет снимки в PostgreSQL и отвечает через Kafka. Через gateway он отдаёт снимки и
  проверяет ISIN облигации перед добавлением сделки.

Топики Kafka:

| Топик | Кто пишет → кто читает | Что передаётся |
|---|---|---|
| `parsing.requests` | risk → parsing | запрос снимка облигации по ISIN |
| `parsing.results` | parsing → risk | снимок или причина, по которой его нет |

### Схема баз данных

![Схема баз данных](images/project-database-scheme.png)

У каждого сервиса своя база PostgreSQL. Базы risk и parsing связывает только ID снимка (`instrument_snapshot_id`),
который приходит через Kafka.

### Что на схемах устарело

С 16.12.2026 в проекте нет сервиса уведомлений и писем: email не подтверждается и не меняется, а зарегистрироваться
можно только с email, который разрешил администратор. Поэтому:
- блоков **Notification service** и **Email** и стрелки от auth service к Kafka больше нет;
- в базе auth service нет таблицы `email_codes` и поля `users.is_verified`, зато есть поле `users.role` (`USER` или
  `ADMIN`) и таблица `allowed_emails`.

## Локальный запуск

Нужны Docker с Compose и bash (на Windows подойдёт Git Bash). Сначала создайте `.env`:

```bash
cp .env.example .env
```

- Пароли баз и Redis можно оставить пустыми: тогда везде `admin`.
- `ADMIN_EMAIL_1`…`ADMIN_EMAIL_4` и `ADMIN_PASSWORD_1`…`ADMIN_PASSWORD_4` — администраторы, которых создаст `seed.sh`.
  Пароли — из латинских букв и цифр, не короче 8 символов.
- `CORS_ORIGINS=http://localhost:5173` — адрес dev-сервера frontend. Без него gateway из этого compose-файла
  отклоняет запросы frontend.

### Весь проект из образов

```bash
docker compose up -d api-gateway
./seed.sh
```

`api-gateway` запускает с собой весь backend: сервисы, базы, Redis и Kafka. Контейнер frontend не нужен: frontend
запускается dev-сервером из своего репозитория (`npm ci && npm run dev`, затем http://localhost:5173). Войдите
администратором и разрешите на странице «Администрирование» email для регистрации обычных пользователей.

Образы сервисов берутся с Docker Hub (`kekishev/stock-calculator-*`), там лежит версия из `main`. Свою версию сервиса
можно собрать в его репозитории: `docker build -t kekishev/stock-calculator-<сервис>:latest .` (нативная сборка идёт
около 10 минут и требует до 5 ГБ памяти).

### Разработка сервисов

Для разработки из этого файла запускается только инфраструктура:

```bash
docker compose up -d auth-db auth-redis risk-db risk-redis parsing-db kafka-init
```

Сервисы запускаются в dev-режиме Quarkus по инструкциям из их README: auth на порту 8081, risk на 8082, parsing на
8083 и gateway на 8090. Это адреса по умолчанию у gateway и у frontend, поэтому вся цепочка работает без настройки.
Когда сервисы создадут таблицы, запустите `./seed.sh`. Не запускайте сервис одновременно в контейнере и в dev-режиме:
они делят базу и топики Kafka.

Порты инфраструктуры (все открыты только на 127.0.0.1):

| Что | Порт | Что | Порт |
|---|---|---|---|
| auth DB (`postgres`) | 5440 | auth Redis | 6390 |
| risk DB (`risk_db`) | 5441 | risk Redis | 6391 |
| parsing DB (`parsing_db`) | 5442 | Kafka | 9094 |

Пользователь баз — `postgres`, пароли — из `.env` (по умолчанию `admin`).

## Развёртывание

- Сервер — `89.30.197.37`, проект лежит в `/projects/dv01`: `docker-compose.yaml`, `.env` (`chmod 600`), `seed.sh` и
  `nginx/dv01.conf`. Имя compose-проекта — `dv01-backend`.
- nginx сервера отдаёт frontend по адресу https://89.30.197.37/ и передаёт `/api/` в API gateway.
- Каждому контейнеру задан `mem_limit`: у сервера 4 ГБ памяти без swap.
- Схемы баз — единственные миграции V1. Изменённая V1 требует новых томов (`docker compose down -v` удаляет данные) и
  повторного `./seed.sh`.

## CI/CD

Пайплайны GitLab запускаются на merge request и на `main`. Деплой идёт только из `main`.

| Репозиторий | Merge request и `main` | Только `main` |
|---|---|---|
| api-gateway, auth-service, risk-service, parsing-service | `mvn test` | нативный образ → Docker Hub `kekishev/stock-calculator-*:latest`, затем на сервере `docker compose pull` и `docker compose up -d --no-deps` этого сервиса |
| frontend | `npm ci`, `npm run lint`, `npm run build` | образ nginx → `kekishev/stock-calculator-frontend:latest`, затем обновление сервиса `frontend` на сервере |
| documentation | — | при изменении `docker-compose.yaml` или `seed.sh` они копируются в `/projects/dv01`, затем `docker compose up -d --remove-orphans` |

`.env` с паролями есть только на сервере, CI его не трогает. `seed.sh` нужен только для новых баз и запускается вручную.

### Переменные GitLab

Задаются в Settings → CI/CD → Variables группы `team-anonyms/dv01-calculation-module`, тогда их получают все проекты.
Флаг Protected открывает переменную только защищённым веткам, а `main` защищена по умолчанию.

| Переменная | Значение | Флаги | Где нужна |
|---|---|---|---|
| `DOCKERHUB_LOGIN` | `kekishev` | Protected | все репозитории, кроме documentation |
| `DOCKERHUB_PASSWORD` | access token Docker Hub с правами Read & Write | Protected, Masked | все репозитории, кроме documentation |
| `SSH_REMOTE_HOST` | `89.30.197.37` | Protected | все репозитории |
| `SSH_PRIVATE_KEY` | приватный ключ целиком, со строками `BEGIN` и `END`; его публичный ключ должен быть в `/root/.ssh/authorized_keys` сервера | Protected | все репозитории |

Тип всех переменных — Variable, не File. `SSH_PRIVATE_KEY` нельзя пометить Masked: GitLab маскирует только
однострочные значения.
