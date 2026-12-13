locals {
  static_base_url = "https://${yandex_storage_bucket.static.bucket}.storage.yandexcloud.net/static"
  function_url    = "https://functions.yandexcloud.net/${yandex_function.analyze.id}"
}

resource "yandex_compute_instance" "app" {
  name               = "${var.name_prefix}-vm"
  zone               = var.zone
  platform_id        = "standard-v3"
  service_account_id = yandex_iam_service_account.app.id

  resources {
    cores         = 2
    memory        = 4
    core_fraction = 50
  }

  boot_disk {
    initialize_params {
      image_id = var.image_id
      size     = var.boot_disk_size
      type     = var.boot_disk_type
    }
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.main.id
    security_group_ids = [yandex_vpc_security_group.vm.id]
    nat                = true
  }

  metadata = {
    user-data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
      ssh_public_key  = trimspace(file(pathexpand(var.ssh_public_key_path)))
      requirements    = file("${path.module}/../app/requirements.txt")
      ydb_endpoint    = "grpcs://${yandex_ydb_database_serverless.main.ydb_api_endpoint}"
      ydb_database    = yandex_ydb_database_serverless.main.database_path
      static_base_url = local.static_base_url
      function_url    = local.function_url
      artifact_bucket = yandex_storage_bucket.artifacts.bucket
      artifact_key    = yandex_storage_object.app.key
      test_endpoint   = var.enable_test_endpoint ? "1" : "0"
    })
  }

  depends_on = [
    yandex_resourcemanager_folder_iam_member.app_ydb,
    yandex_storage_object.static,
    yandex_function_iam_binding.invoker,
    yandex_storage_bucket_iam_binding.artifacts_reader,
  ]
}
