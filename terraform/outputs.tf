output "public_ip" {
  description = "Зарезервированный публичный IPv4 ВМ."
  value       = yandex_compute_instance.app.network_interface[0].nat_ip_address
}

output "private_ip" {
  value = yandex_compute_instance.app.network_interface[0].ip_address
}

output "ssh_command" {
  value = "ssh vmadmin@${yandex_compute_instance.app.network_interface[0].nat_ip_address}"
}

output "alb_public_ip" {
  description = "Публичный адрес балансировщика, единственная точка входа."
  value       = yandex_alb_load_balancer.app.listener[0].endpoint[0].address[0].external_ipv4_address[0].address
}

output "alb_url" {
  description = "Адрес приложения через балансировщик."
  value       = "http://${yandex_alb_load_balancer.app.listener[0].endpoint[0].address[0].external_ipv4_address[0].address}/"
}

output "artifacts_bucket" {
  value = yandex_storage_bucket.artifacts.bucket
}

output "bucket_name" {
  value = yandex_storage_bucket.static.bucket
}

output "static_base_url" {
  value = local.static_base_url
}

output "ydb_endpoint" {
  value = "grpcs://${yandex_ydb_database_serverless.main.ydb_api_endpoint}"
}

output "ydb_database" {
  value = yandex_ydb_database_serverless.main.database_path
}

output "function_url" {
  value = local.function_url
}
