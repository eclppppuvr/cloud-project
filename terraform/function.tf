data "archive_file" "function" {
  type        = "zip"
  source_dir  = "${path.module}/../function"
  output_path = "${path.module}/.build/function.zip"
}

resource "yandex_function" "analyze" {
  name              = "${var.name_prefix}-analyze"
  description       = "Статистика текста заметки (слова, символы)"
  runtime           = "python312"
  entrypoint        = "index.handler"
  memory            = 128
  execution_timeout = "5"
  user_hash         = data.archive_file.function.output_base64sha256

  content {
    zip_filename = data.archive_file.function.output_path
  }
}

# Функция приватная: вызвать её может только сервисный аккаунт приложения.
resource "yandex_function_iam_binding" "invoker" {
  function_id = yandex_function.analyze.id
  role        = "functions.functionInvoker"
  members     = ["serviceAccount:${yandex_iam_service_account.app.id}"]
}
