# Дашборд Monium по метрикам балансировщика (запросы, ошибки 5xx, задержка).
# Алерт и канал уведомлений провайдер не поддерживает (для Monium есть только yandex_monitoring_dashboard),
# поэтому они создаются в консоли, шаги описаны в README.
locals {
  alb_labels = "service=\"application-load-balancer\", backend_group=\"${yandex_alb_backend_group.app.name}\""
}

resource "yandex_monitoring_dashboard" "app" {
  name        = "${var.name_prefix}-dashboard"
  title       = "Заметки: балансировщик и приложение"
  description = "Запросы, ошибки 5xx и задержка ответов через ALB"

  widgets {
    title {
      text = "Трафик через балансировщик ${yandex_alb_load_balancer.app.name}"
      size = "TITLE_SIZE_M"
    }
    position {
      x = 0
      y = 0
      w = 24
      h = 2
    }
  }

  widgets {
    chart {
      chart_id       = "requests"
      title          = "Запросы в секунду по кодам ответа"
      display_legend = true
      queries {
        target {
          query = "{${local.alb_labels}, name=\"load_balancer.requests_count_per_second\"}"
        }
      }
    }
    position {
      x = 0
      y = 2
      w = 12
      h = 8
    }
  }

  widgets {
    chart {
      chart_id       = "errors5xx"
      title          = "Ошибки 5xx (приложение недоступно)"
      display_legend = true
      queries {
        target {
          query = "{${local.alb_labels}, name=\"load_balancer.requests_count_per_second\", code=\"5*\"}"
        }
      }
    }
    position {
      x = 12
      y = 2
      w = 12
      h = 8
    }
  }

  widgets {
    chart {
      chart_id       = "latency"
      title          = "Задержка ответа, 95-й перцентиль, мс"
      display_legend = true
      queries {
        target {
          query = "histogram_percentile(95, \"bin\", {${local.alb_labels}, name=\"load_balancer.requests_latency_milliseconds\"})"
        }
      }
    }
    position {
      x = 0
      y = 10
      w = 24
      h = 8
    }
  }
}
