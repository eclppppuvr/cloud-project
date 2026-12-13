terraform {
  required_version = ">= 1.5.0"

  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = "0.259.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
  }
}

# Учётные данные задаются через окружение (YC_TOKEN, YC_CLOUD_ID), а не в файлах.
provider "yandex" {
  folder_id = var.folder_id
  zone      = var.zone
}
