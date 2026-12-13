resource "yandex_alb_target_group" "app" {
  name = "${var.name_prefix}-tg"

  target {
    subnet_id  = yandex_vpc_subnet.main.id
    ip_address = yandex_compute_instance.app.network_interface[0].ip_address
  }
}

resource "yandex_alb_backend_group" "app" {
  name = "${var.name_prefix}-bg"

  http_backend {
    name             = "app"
    weight           = 1
    port             = 80
    target_group_ids = [yandex_alb_target_group.app.id]

    healthcheck {
      timeout             = "2s"
      interval            = "5s"
      healthy_threshold   = 2
      unhealthy_threshold = 2

      # Проверяем приложение, а не только Nginx: при падении gunicorn цель станет нездоровой.
      http_healthcheck {
        path = "/api/health"
      }
    }
  }
}

resource "yandex_alb_http_router" "app" {
  name = "${var.name_prefix}-router"
}

resource "yandex_alb_virtual_host" "app" {
  name           = "${var.name_prefix}-vhost"
  http_router_id = yandex_alb_http_router.app.id

  route {
    name = "all"
    http_route {
      http_route_action {
        backend_group_id = yandex_alb_backend_group.app.id
        timeout          = "10s"
      }
    }
  }
}

resource "yandex_alb_load_balancer" "app" {
  name               = "${var.name_prefix}-alb"
  network_id         = yandex_vpc_network.main.id
  security_group_ids = [yandex_vpc_security_group.alb.id]

  allocation_policy {
    location {
      zone_id   = var.zone
      subnet_id = yandex_vpc_subnet.main.id
    }
  }

  listener {
    name = "http"
    endpoint {
      address {
        external_ipv4_address {}
      }
      ports = [80]
    }
    http {
      handler {
        http_router_id = yandex_alb_http_router.app.id
      }
    }
  }
}
