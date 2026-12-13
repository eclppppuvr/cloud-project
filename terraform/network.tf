resource "yandex_vpc_network" "main" {
  name = "${var.name_prefix}-net"
}

resource "yandex_vpc_subnet" "main" {
  name           = "${var.name_prefix}-subnet-${var.zone}"
  zone           = var.zone
  network_id     = yandex_vpc_network.main.id
  v4_cidr_blocks = ["10.30.0.0/24"]
}

# Балансировщик: единственная точка входа из интернета.
resource "yandex_vpc_security_group" "alb" {
  name       = "${var.name_prefix}-alb-sg"
  network_id = yandex_vpc_network.main.id

  ingress {
    description    = "HTTP от пользователей"
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description       = "Проверки состояния самого балансировщика"
    protocol          = "TCP"
    port              = 30080
    predefined_target = "loadbalancer_healthchecks"
  }

  egress {
    description    = "Запросы к бэкендам"
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

# ВМ: HTTP принимает только от балансировщика, из интернета напрямую закрыта.
resource "yandex_vpc_security_group" "vm" {
  name       = "${var.name_prefix}-vm-sg"
  network_id = yandex_vpc_network.main.id

  ingress {
    description       = "HTTP только от балансировщика"
    protocol          = "TCP"
    port              = 80
    security_group_id = yandex_vpc_security_group.alb.id
  }

  dynamic "ingress" {
    for_each = var.enable_ssh ? [1] : []
    content {
      description    = "SSH только с доверенного адреса (отладка)"
      protocol       = "TCP"
      port           = 22
      v4_cidr_blocks = [var.ssh_allowed_cidr]
    }
  }

  egress {
    description    = "Исходящий трафик: пакеты, бакет, YDB, Cloud Function"
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}
