resource "yandex_ydb_database_serverless" "main" {
  name                = "${var.name_prefix}-db"
  folder_id           = var.folder_id
  deletion_protection = false
}
