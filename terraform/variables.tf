variable "folder_id" {
  type        = string
  description = "Идентификатор учебного каталога."
}

variable "zone" {
  type        = string
  description = "Зона доступности для подсети и ВМ."
  default     = "ru-central1-a"
}

variable "bucket_name" {
  type        = string
  description = "Глобально уникальное имя бакета для статики (строчные латинские буквы, цифры, дефисы)."

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{2,61}[a-z0-9]$", var.bucket_name))
    error_message = "Имя бакета: 3-63 символа, строчные латинские буквы, цифры и дефисы."
  }
}

variable "ssh_public_key_path" {
  type        = string
  description = "Путь к ПУБЛИЧНОМУ ключу (.pub) для пользователя vmadmin. Приватный ключ сюда не указывать."

  validation {
    condition = can(regex(
      "^(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp(256|384|521))[ \t]+[A-Za-z0-9+/]+=*([ \t]+[^\r\n]*)?$",
      trimspace(file(pathexpand(var.ssh_public_key_path)))
    ))
    error_message = "Файл должен содержать один публичный ключ OpenSSH (Ed25519, RSA или ECDSA)."
  }
}

variable "enable_ssh" {
  type        = bool
  description = "Открыть SSH (порт 22) для ssh_allowed_cidr. По умолчанию закрыт: приложение разворачивается само."
  default     = false
}

variable "ssh_allowed_cidr" {
  type        = string
  description = "Откуда разрешён SSH при enable_ssh = true, например 203.0.113.10/32."
  default     = "127.0.0.1/32"
}

variable "boot_disk_type" {
  type        = string
  description = "Тип загрузочного диска (network-hdd или network-ssd; для SSD нужна свободная квота)."
  default     = "network-hdd"
}

variable "boot_disk_size" {
  type        = number
  description = "Размер загрузочного диска, ГБ (для образа Ubuntu не меньше 10)."
  default     = 10
}

variable "image_id" {
  type        = string
  description = "Идентификатор образа Ubuntu LTS (проверьте актуальный в Marketplace или через yc compute image get)."
  default     = "fd8srlfev3g3cqjm9rl9"
}

variable "name_prefix" {
  type        = string
  description = "Префикс имён ресурсов проекта."
  default     = "notes"
}

variable "enable_test_endpoint" {
  type        = bool
  description = "Включить /api/test-error (возвращает HTTP 500) для проверки дашборда и алерта. После проверки выключите."
  default     = false
}
