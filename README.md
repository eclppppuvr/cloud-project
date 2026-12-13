# Заметки: облачный проект на Yandex Cloud (этапы 1–2)

CRUD-приложение «Заметки» (Flask + YDB Serverless), статика в Object Storage,
подсчёт статистики текста в Cloud Function, инфраструктура описана в Terraform.
Балансировщик (ALB), мониторинг (Monium) и пересоздание с нуля добавляются на этапах 3–4.

## Что уже закрыто

| Требование гайда | Как закрыто | Этап |
|---|---|---|
| 01 CRUD | `app/app.py`, `app/store.py`, тесты `app/tests` | 1 |
| 02 Стек и запуск | Python 3 + Flask, версии в `app/requirements.txt`, запуск ниже | 1 |
| 03 Статика в Object Storage | `terraform/storage.tf`: бакет, объекты `static/*` с MIME-типами | 2 |
| 05 Terraform | `terraform/`: один корневой проект | 2 (база) |
| 06 VPC | `terraform/network.tf`: сеть, подсеть, группа безопасности | 2 (база) |
| 07 Serverless | YDB Serverless + Cloud Function `notes-analyze` | 1–2 |
| 04 ALB | `terraform/alb.tf`: балансировщик, роутер, группа бэкендов, проверка `/api/health` | 3 |
| 08 Monium | — | 4 |

## Состав

```
app/            Flask-приложение (app.py, store.py, templates/, static/, tests/)
function/       Cloud Function (index.py)
terraform/      Инфраструктура: сеть, бакет, YDB, функция, ВМ с cloud-init
```

Стек: Python 3, Flask 3.1.2, gunicorn 23.0.0, ydb SDK 3.39.0, requests 2.32.5,
Terraform >= 1.5 (провайдер yandex-cloud/yandex 0.259.0), Nginx на ВМ.

## API

| Метод | Путь | Действие |
|---|---|---|
| GET | `/` | HTML-страница (JS берёт данные из API) |
| GET | `/api/health` | состояние приложения, возвращает имя экземпляра (на ВМ `/health` отдаёт Nginx) |
| GET / POST | `/api/notes` | список / создание (`{"title": "...", "body": "..."}`) |
| GET / PUT / DELETE | `/api/notes/<id>` | чтение / изменение / удаление |

При создании и изменении приложение вызывает Cloud Function: она возвращает число слов и символов,
которые сохраняются в записи. Если функция недоступна, приложение считает значения локально.

## Локальный запуск и тесты

```sh
cd app
python3 -m venv .venv && . .venv/bin/activate        # Windows: .venv\Scripts\Activate.ps1
pip install -r requirements.txt pytest
python -m pytest -q                                   # 14 тестов, облако не нужно
python app.py                                         # http://localhost:8080, данные в notes.db (SQLite)
```

Без `YDB_ENDPOINT` и `YDB_DATABASE` приложение работает на SQLite. Чтобы проверить YDB локально:
`export YDB_ENDPOINT=... YDB_DATABASE=... YDB_ACCESS_TOKEN=$(yc iam create-token)`.

## Развёртывание (рекомендуется из Cloud Shell)

Cloud Shell выходит в сеть Yandex Cloud, поэтому SSH и `scp` к ВМ работают и там, где домашний
провайдер режет порт 22.

1. Выложите проект в Git-репозиторий и клонируйте его в Cloud Shell: `git clone <url> && cd <папка>`.
2. Создайте SSH-ключ (если нет) и узнайте адрес Cloud Shell для ограничения SSH:
   ```sh
   ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N ""
   curl -s https://api.ipify.org; echo
   ```
3. Переменные окружения для Terraform (секретов в файлах нет):
   ```sh
   export YC_TOKEN=$(yc iam create-token)
   export YC_CLOUD_ID=$(yc config get cloud-id)
   export YC_FOLDER_ID=$(yc config get folder-id)
   ```
4. Заполните переменные и разверните:
   ```sh
   cd terraform
   cp terraform.tfvars.example terraform.tfvars   # впишите bucket_name, ssh_allowed_cidr (адрес из шага 2 + /32)
   terraform init
   terraform validate
   terraform plan
   terraform apply
   ```
   Если `terraform init` не может скачать провайдеры, подключите зеркало Yandex Cloud в `~/.terraformrc`:
   ```hcl
   provider_installation {
     network_mirror {
       url     = "https://terraform-mirror.yandexcloud.net/"
       include = ["registry.terraform.io/*/*"]
     }
     direct {
       exclude = ["registry.terraform.io/*/*"]
     }
   }
   ```
5. Запишите `terraform output public_ip`. Подождите 3–5 минут, пока cloud-init поставит пакеты:
   ```sh
   ssh vmadmin@<public_ip> 'cloud-init status --wait'
   ```

## Ручной запуск кода на ВМ (этап 2)

```sh
# из корня проекта в Cloud Shell
scp -r app/* vmadmin@<public_ip>:/opt/notes/app/
ssh vmadmin@<public_ip>
```
На ВМ:
```sh
cd /opt/notes/app
set -a; . /etc/notes.env; set +a                     # адреса YDB, бакета, функции
/opt/notes/venv/bin/gunicorn -w 2 -b 127.0.0.1:8080 app:app
```
В другой SSH-сессии (или из Cloud Shell) проверьте:
```sh
curl -fsS http://<public_ip>/health        # Nginx, работает сразу после cloud-init
curl -fsS http://<public_ip>/api/health    # приложение, после ручного запуска
curl -s -X POST http://<public_ip>/api/notes -H 'Content-Type: application/json' \
     -d '{"title":"Первая","body":"раз два три"}'
curl -s http://<public_ip>/api/notes
```
Откройте `http://<public_ip>/` в браузере. На вкладке Network запросы `style.css` и `app.js`
должны идти на `https://<бакет>.storage.yandexcloud.net/static/...`, а в бакете (консоль Object Storage)
эти объекты должны быть видны. Таблица `notes` создаётся приложением при первом обращении к YDB.

Чтобы приложение работало как служба, выполните `sudo systemctl enable --now notes`
(unit установлен cloud-init, на этапе 2 запуск остаётся ручным).

## Что показать на этапах 1–2

- Все четыре CRUD-операции: создайте запись, прочитайте, измените одно поле, удалите и убедитесь, что её нет в списке.
- Запрос статики в Network и те же файлы в бакете, MIME-типы `text/css` и `application/javascript`.
- `terraform validate` и `terraform plan` без ошибок.
- Запись в YDB (консоль YDB → база `notes-db` → таблица `notes`) и вызов функции (консоль Cloud Functions → `notes-analyze` → логи).

## Безопасность

- В репозиторий не попадают `*.tfstate`, `terraform.tfvars`, ключи и `.env` (см. `.gitignore`).
  В state лежит статический ключ сервисного аккаунта `notes-storage-sa`, поэтому state нельзя коммитить.
- SSH разрешён только с `ssh_allowed_cidr`, вход по паролю отключён, пользователь `vmadmin` с ключом.
- Приложение ходит в YDB и Cloud Function с токеном сервисного аккаунта ВМ (из метаданных), ключей в коде нет.
- Публично читаются только объекты бакета (`static/*`), список файлов закрыт.
- Группа безопасности: на этапе 3 прямой HTTP из интернета закрывается, вход идёт через ALB.

## Удаление

```sh
cd terraform && terraform destroy
```
Проверьте в консоли, что не остались ВМ, диски, публичные адреса, бакет, база YDB и функция.

## Этап 3: балансировщик, порты и права

- Вход из интернета только через ALB (`terraform output alb_url`). Группа безопасности ВМ принимает порт 80 только от группы безопасности ALB; SSH закрыт (`enable_ssh = false`).
- Код приложения публикуется как артефакт в закрытый бакет `<bucket_name>-artifacts`; ВМ скачивает его сама токеном сервисного аккаунта `notes-app-sa` (роль `storage.viewer` только на этот бакет). Ручной `scp` не нужен.
- Права сервисных аккаунтов: `notes-app-sa` (ВМ) получает `ydb.editor` на каталог, `storage.viewer` на бакет артефактов и `functions.functionInvoker` на функцию; `notes-storage-sa` используется только Terraform для загрузки в бакеты.
- Обновление кода: `terraform apply -replace=yandex_compute_instance.app` (ВМ пересоздаётся и скачивает свежую версию).

## Этап 4: мониторинг и пересоздание с нуля

- **Дашборд** создаёт Terraform (`terraform/monitoring.tf`): запросы по кодам ответа, ошибки 5xx, задержка (95-й перцентиль) по метрикам ALB.
- **Алерт и канал уведомлений** создаются в консоли Monium (провайдер Terraform поддерживает только дашборды): канал e-mail, алерт на `load_balancer.requests_count_per_second` с `code="5*"`; для проверки включите `enable_test_endpoint = true` в `terraform.tfvars`, примените `terraform apply -replace=yandex_compute_instance.app` и отправьте запросы на `http://<адрес ALB>/api/test-error` (возвращает настоящую 500 через балансировщик); после проверки верните `false`.
- **Пересоздание с нуля:** `terraform destroy`, затем `terraform apply`. ВМ сама скачивает код из закрытого бакета, ручных шагов нет. После пересоздания проверьте `terraform output alb_url` и `/api/health`.
