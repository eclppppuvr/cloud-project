# Код приложения публикуется как артефакт в ЗАКРЫТЫЙ бакет (без анонимного доступа).
# ВМ скачивает его сама токеном своего сервисного аккаунта, ручной scp не нужен.
data "archive_file" "app" {
  type        = "tar.gz"
  source_dir  = "${path.module}/../app"
  output_path = "${path.module}/.build/app.tgz"
  excludes    = ["tests", "__pycache__", "notes.db"]
}

resource "yandex_storage_bucket" "artifacts" {
  bucket     = "${var.bucket_name}-artifacts"
  access_key = yandex_iam_service_account_static_access_key.storage.access_key
  secret_key = yandex_iam_service_account_static_access_key.storage.secret_key

  force_destroy = true

  depends_on = [yandex_resourcemanager_folder_iam_member.storage_admin]
}

resource "yandex_storage_object" "app" {
  bucket     = yandex_storage_bucket.artifacts.bucket
  access_key = yandex_iam_service_account_static_access_key.storage.access_key
  secret_key = yandex_iam_service_account_static_access_key.storage.secret_key
  # Хэш в имени: изменился код -> новый ключ -> новая ВМ получает свежую версию.
  key          = "app-${data.archive_file.app.output_md5}.tgz"
  source       = data.archive_file.app.output_path
  content_type = "application/gzip"
}

# ВМ может только читать артефакты, и только из этого бакета.
resource "yandex_storage_bucket_iam_binding" "artifacts_reader" {
  bucket  = yandex_storage_bucket.artifacts.bucket
  role    = "storage.viewer"
  members = ["serviceAccount:${yandex_iam_service_account.app.id}"]
}
