locals {
  static_dir = "${path.module}/../app/static"

  mime_types = {
    css  = "text/css; charset=utf-8"
    js   = "application/javascript; charset=utf-8"
    svg  = "image/svg+xml"
    png  = "image/png"
    jpg  = "image/jpeg"
    jpeg = "image/jpeg"
    ico  = "image/x-icon"
    woff2 = "font/woff2"
  }

  static_files = fileset(local.static_dir, "**")
}

resource "yandex_storage_bucket" "static" {
  bucket     = var.bucket_name
  access_key = yandex_iam_service_account_static_access_key.storage.access_key
  secret_key = yandex_iam_service_account_static_access_key.storage.secret_key

  # Публично читаются только объекты, список файлов не раскрывается.
  anonymous_access_flags {
    read = true
    list = false
  }

  # Нужно для сценария «terraform destroy -> apply» на этапе 4.
  force_destroy = true

  depends_on = [yandex_resourcemanager_folder_iam_member.storage_admin]
}

resource "yandex_storage_object" "static" {
  for_each = local.static_files

  bucket       = yandex_storage_bucket.static.bucket
  access_key   = yandex_iam_service_account_static_access_key.storage.access_key
  secret_key   = yandex_iam_service_account_static_access_key.storage.secret_key
  key          = "static/${each.value}"
  source       = "${local.static_dir}/${each.value}"
  content_type = lookup(local.mime_types, element(reverse(split(".", each.value)), 0), "application/octet-stream")
}
