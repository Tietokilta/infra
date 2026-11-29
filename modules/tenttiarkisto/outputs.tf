# Shared with KurssiKone, which reads and writes the exam archive during the transition
output "db_name" {
  value = module.service_database.db_name
}

output "db_user" {
  value = module.service_database.db_user
}

output "db_password" {
  value     = module.service_database.db_password
  sensitive = true
}

output "storage_connection_string" {
  value     = azurerm_storage_account.tenttiarkisto_storage_account.primary_connection_string
  sensitive = true
}

output "storage_container_name" {
  value = azurerm_storage_container.tenttiarkisto_storage_container.name
}

output "app_id" {
  value = azurerm_linux_web_app.tenttiarkisto.id
}
