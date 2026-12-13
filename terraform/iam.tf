# Сервисный аккаунт приложения: привязан к ВМ, токен берётся из метаданных.
resource "yandex_iam_service_account" "app" {
  name = "${var.name_prefix}-app-sa"
}

resource "yandex_resourcemanager_folder_iam_member" "app_ydb" {
  folder_id = var.folder_id
  role      = "ydb.editor"
  member    = "serviceAccount:${yandex_iam_service_account.app.id}"
}

# Отдельный аккаунт для создания бакета и загрузки статики (нужен статический ключ).
resource "yandex_iam_service_account" "storage_admin" {
  name = "${var.name_prefix}-storage-sa"
}

resource "yandex_resourcemanager_folder_iam_member" "storage_admin" {
  folder_id = var.folder_id
  role      = "storage.admin"
  member    = "serviceAccount:${yandex_iam_service_account.storage_admin.id}"
}

resource "yandex_iam_service_account_static_access_key" "storage" {
  service_account_id = yandex_iam_service_account.storage_admin.id
  description        = "Загрузка статики в бакет (ключ хранится в state, state не коммитить)"
}
