terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~>5.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~>3.0"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~>5.0"
    }
    dns = {
      source  = "hashicorp/dns"
      version = "~>3.4"
    }
    acme = {
      source = "vancluever/acme"
      # 3.0.0 is the only release that migrates acme_certificate state written by 2.x
      # (schema 5); later releases skip that step and replace every certificate.
      # Raise it only after an apply with 3.0.0 has rewritten the state.
      version = "3.0.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~>4.0"
    }
    mailgun = {
      source  = "wgebis/mailgun"
      version = "~>0.10"
    }
    postgresql = {
      source  = "cyrilgdn/postgresql"
      version = "~>1.13"
    }
  }
  backend "azurerm" {
    container_name       = "tfstate"
    key                  = "terraform.tfstate"
    resource_group_name  = "terraform-state"
    storage_account_name = "tikprodterraform"
  }
}

provider "azurerm" {
  features {}
  subscription_id = "3aa1704b-82a5-478f-bc57-2cf4f0876a5e"
}

provider "azuread" {
}

provider "dns" {
}

provider "acme" {
  server_url = "https://acme-v02.api.letsencrypt.org/directory"
}

provider "mailgun" {
  api_key = module.keyvault.secrets["mailgun-terraform-api-key"]
}

provider "cloudflare" {
  api_token = module.keyvault.secrets["cloudflare-api-token"]
}

provider "postgresql" {
  host      = module.common.postgres_server_fqdn
  port      = 5432
  username  = module.common.postgres_admin_username
  password  = module.common.postgres_admin_password
  sslmode   = "require"
  superuser = false
}


locals {
  resource_group_location = "northeurope"
  cloudflare_account_id   = "06aec0668de6760376b202e63643f132"
  tikpannu_ip             = "46.62.222.17"
}

resource "cloudflare_zone" "tietokilta" {
  account = { id = local.cloudflare_account_id }
  name    = "tietokilta.fi"
}

resource "cloudflare_zone" "tietokila" {
  account = { id = local.cloudflare_account_id }
  name    = "tietokila.fi"
}

resource "cloudflare_zone" "muistinnollaus" {
  account = { id = local.cloudflare_account_id }
  name    = "muistinnollaus.fi"
}

resource "cloudflare_zone" "tenttiarkisto" {
  account = { id = local.cloudflare_account_id }
  name    = "tenttiarkisto.fi"
}

resource "cloudflare_zone" "ylikellotus" {
  account = { id = local.cloudflare_account_id }
  name    = "ylikellotus.fi"
}

resource "cloudflare_zone" "kurssikone" {
  account = { id = local.cloudflare_account_id }
  name    = "kurssikone.com"
}

resource "cloudflare_zone" "ufositsit" {
  account = { id = local.cloudflare_account_id }
  name    = "ufosits.it"
}

import {
  to = cloudflare_zone.tietokilta
  id = "e3193fc9edbb2b28f743a6d7743176f8"
}
import {
  to = cloudflare_zone.tietokila
  id = "316c40dc8ddd4ae3a4b2252b8ffb09ba"
}
import {
  to = cloudflare_zone.muistinnollaus
  id = "0c3095429c5c1bfbdfc7d8478caf70c0"
}
import {
  to = cloudflare_zone.tenttiarkisto
  id = "508eea4e22d6e6e2c3c78f0536d207a9"
}
import {
  to = cloudflare_zone.ylikellotus
  id = "aadd380eabe1b2fc33de6e7532c831b7"
}
import {
  to = cloudflare_zone.ufositsit
  id = "c22aa3504940aef91e13043ede6cbfc3"
}

module "keyvault" {
  source                  = "./modules/keyvault"
  env_name                = "prod"
  resource_group_name     = module.common.resource_group_name
  resource_group_location = local.resource_group_location
  keyvault_secrets = [
    "digitransit-subscription-key",
    "ilmo-auth-jwt-secret",
    "ilmo-edit-token-secret",
    "ilmo-mailgun-api-key",
    "ilmo-mailgun-domain",
    "ilmo-stripe-api-key",
    "ilmo-stripe-webhook-secret",
    "ilmo-staging-stripe-api-key",
    "ilmo-staging-stripe-webhook-secret",
    "invoice-mailgun-api-key",
    "tikjob-ghost-mail-username",
    "tikjob-ghost-mail-password",
    "tenttiarkisto-django-secret-key",
    "github-app-key",
    "google-oauth-client-id",
    "google-oauth-client-secret",
    "muistinnollaus-smtp-email",
    "muistinnollaus-smtp-password",
    "muistinnollaus-strapi-token",
    "muistinnollaus-paytrail-merchant-id",
    "muistinnollaus-paytrail-secret-key",
    "mongodb-atlas-public-key",
    "mongodb-atlas-private-key",
    "github-challenge-value",
    "mailgun-sender",
    "mailgun-receiver",
    "mailgun-api-key",
    "mailgun-domain",
    "mailgun-url",
    "oldweb-ghcr-access-token",
    "tikjob-tg-bot-token",
    "tikjob-tg-ghost-hook-secret",
    "vaultwarden-api-key",
    "vaultwarden-smtp-username",
    "vaultwarden-smtp-password",
    "status-telegram-token",
    "status-telegram-channel-id",
    "registry-stripe-api-key",
    "registry-stripe-webhook-secret",
    "mailgun-terraform-api-key",
    "cloudflare-api-token",
    "running-challenge-client-id",
    "running-challenge-client-secret",
    "kurssikone-sisu-api-key",
    "kurssikone-admin-secret",
    "ufositsit-contact-telegram",
    "ufositsit-mobilepay-number",
    "pakuvaraus-mailgun-api-key"
  ]
}

module "cloudflare" {
  source = "./modules/cloudflare"

  zone_id                = cloudflare_zone.tietokilta.id
  github_challenge_value = module.keyvault.secrets["github-challenge-value"]
  # Hardcoded to avoid circular dependency with modules that consume cloudflare.zone_id
  dmarc_report_domains = [
    "list.tietokilta.fi",
    "list.tietokila.fi",
    "rekry.tietokilta.fi",
    "ilmo.tietokilta.fi",
    "laskutus.tietokilta.fi",
    "vaalit.tietokilta.fi",
    "rekisteri.tietokilta.fi",
    "ufosits.it",
  ]
  full_ssl_hosts = ["old.tietokilta.fi"]
}

moved {
  from = module.oldweb.cloudflare_ruleset.static_site_ssl
  to   = module.cloudflare.cloudflare_ruleset.config_rules
}

module "mailman" {
  source = "./modules/dns/mailman"

  subdomain          = "list"
  cloudflare_zone_id = module.cloudflare.zone_id

  dkim_selector = "mta"
  dkim_key      = "k=rsa; p=MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQDJN6WyS7YQcOKO4MKsSbrYfjL8hh24ot/0uQysHte3eqscbbwCFVlgmsg3423by3e20ZSBMhRXdtIkYdgn8wkfPyZlHVEOvOJBCR+tKqtexxQEbkk8LqmEzVggNZoLLX06wYNqt2Nxl++dlvUuB4IxmPPGQed3Xr7HBT8OZmKJYQIDAQAB"
}
module "mailing_staging" {
  source = "./modules/dns/mailing"

  cloudflare_zone_id = cloudflare_zone.tietokila.id
  subdomain          = "list"

  dkim_selector = "mg"
  dkim_key      = "k=rsa; p=MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQDZGR9aFa3+4SaHMkvO44EzQzbmMPEYqryH1tsgBlNErA5Qd/UNtCgQ+vy1uO2SyOGZDoD6xEDVZ8Mqh4JXXX3GVvEgpESjSlj+RkhCLY9JGVJwkgVWTUD65qkLJ9NpADBMQUhzJgxIv+It3zxbFDUOmLv2+Qee7d/MR1Gfgn/wNwIDAQAB"
}

module "common" {
  source                  = "./modules/common"
  env_name                = "prod"
  resource_group_location = local.resource_group_location
}
resource "azurerm_key_vault_secret" "postgres_admin_user" {
  name         = "postgres-admin-user"
  value        = module.common.postgres_admin_username
  key_vault_id = module.keyvault.keyvault_id
}
resource "azurerm_key_vault_secret" "postgres_admin_password" {
  name         = "postgres-admin-password"
  value        = module.common.postgres_admin_password
  key_vault_id = module.keyvault.keyvault_id
}
resource "azurerm_key_vault_secret" "postgres_backup_user" {
  name         = "postgres-backup-user"
  value        = module.common.postgres_backup_username
  key_vault_id = module.keyvault.keyvault_id
}
resource "azurerm_key_vault_secret" "postgres_backup_password" {
  name         = "postgres-backup-password"
  value        = module.common.postgres_backup_password
  key_vault_id = module.keyvault.keyvault_id
}

module "mongodb" {
  source                    = "./modules/mongodb"
  mongodb_atlas_public_key  = module.keyvault.secrets["mongodb-atlas-public-key"]
  mongodb_atlas_private_key = module.keyvault.secrets["mongodb-atlas-private-key"]
  cluster_name              = "tikweb-serverless-instance"
  project_name              = "tikweb-${terraform.workspace}"
  atlas_region              = "EUROPE_WEST"
}

resource "azurerm_key_vault_secret" "mongo_db_connection_string" {
  name         = "mongo-db-connection-string"
  value        = module.mongodb.db_connection_string
  key_vault_id = module.keyvault.keyvault_id
}

resource "azurerm_key_vault_secret" "mongo_backup_connection_string" {
  name         = "mongodb-backup-connection-string"
  value        = module.mongodb.backup_connection_string
  key_vault_id = module.keyvault.keyvault_id
}

module "web" {
  source                       = "./modules/web"
  resource_group_location      = local.resource_group_location
  resource_group_name          = module.common.resource_group_name
  app_service_plan_id          = module.common.tikweb_app_plan_id
  acme_account_key             = module.common.acme_account_key
  root_zone_name               = cloudflare_zone.tietokilta.name
  subdomain                    = "@"
  environment                  = "prod"
  mongo_connection_string      = "${module.mongodb.db_connection_string}/payload?retryWrites=true&w=majority"
  google_oauth_client_id       = module.keyvault.secrets["google-oauth-client-id"]
  google_oauth_client_secret   = module.keyvault.secrets["google-oauth-client-secret"]
  public_ilmo_url              = "https://${module.ilmo.fqdn}"
  public_laskugeneraattori_url = "https://${module.invoicing.fqdn}"
  public_legacy_url            = "https://${module.oldweb.fqdn}"
  pakuvaraus_url               = "https://${module.pakuvaraus.fqdn}"
  digitransit_subscription_key = module.keyvault.secrets["digitransit-subscription-key"]
  mailgun_sender               = module.keyvault.secrets["mailgun-sender"]
  mailgun_receiver             = module.keyvault.secrets["mailgun-receiver"]
  mailgun_api_key              = module.keyvault.secrets["mailgun-api-key"]
  mailgun_domain               = module.keyvault.secrets["mailgun-domain"]
  mailgun_url                  = module.keyvault.secrets["mailgun-url"]
  cloudflare_zone_id           = module.cloudflare.zone_id
  cloudflare_api_token         = module.keyvault.secrets["cloudflare-api-token"]
}

resource "azurerm_key_vault_secret" "cms_password" {
  name         = "cms-password"
  value        = module.web.payload_password
  key_vault_id = module.keyvault.keyvault_id
}
module "ilmo" {
  source                = "./modules/ilmo"
  environment           = "prod"
  tikweb_rg_name        = module.common.resource_group_name
  tikweb_rg_location    = module.common.resource_group_location
  tikweb_app_plan_id    = module.common.tikweb_app_plan_id
  postgres_server_fqdn  = module.common.postgres_server_fqdn
  postgres_server_id    = module.common.postgres_server_id
  edit_token_secret     = module.keyvault.secrets["ilmo-edit-token-secret"]
  auth_jwt_secret       = module.keyvault.secrets["ilmo-auth-jwt-secret"]
  mailgun_api_key       = module.keyvault.secrets["ilmo-mailgun-api-key"]
  stripe_secret_key     = module.keyvault.secrets["ilmo-stripe-api-key"]
  stripe_webhook_secret = module.keyvault.secrets["ilmo-stripe-webhook-secret"]
  website_url           = "https://tietokilta.fi"

  root_zone_name       = cloudflare_zone.tietokilta.name
  subdomain            = "ilmo"
  acme_account_key     = module.common.acme_account_key
  cloudflare_zone_id   = module.cloudflare.zone_id
  cloudflare_api_token = module.keyvault.secrets["cloudflare-api-token"]
}

module "ilmo_staging" {
  source                = "./modules/ilmo_staging"
  environment           = "staging"
  tikweb_rg_name        = module.common.resource_group_name
  tikweb_rg_location    = module.common.resource_group_location
  tikweb_app_plan_id    = module.common.tikweb_app_plan_id
  postgres_server_fqdn  = module.common.postgres_server_fqdn
  postgres_server_id    = module.common.postgres_server_id
  edit_token_secret     = module.keyvault.secrets["ilmo-edit-token-secret"]
  auth_jwt_secret       = module.keyvault.secrets["ilmo-auth-jwt-secret"]
  mailgun_api_key       = module.keyvault.secrets["ilmo-mailgun-api-key"]
  mailgun_domain        = module.keyvault.secrets["ilmo-mailgun-domain"]
  stripe_secret_key     = module.keyvault.secrets["ilmo-staging-stripe-api-key"]
  stripe_webhook_secret = module.keyvault.secrets["ilmo-staging-stripe-webhook-secret"]
  website_url           = "https://tietokilta.fi"
}

module "histotik" {
  source                  = "./modules/histotik"
  env_name                = "prod"
  resource_group_location = local.resource_group_location

  root_zone_name     = cloudflare_zone.tietokilta.name
  subdomain          = "histotik"
  cloudflare_zone_id = module.cloudflare.zone_id
}

module "tenttiarkisto" {
  source                       = "./modules/tenttiarkisto"
  env_name                     = "prod"
  postgres_resource_group_name = module.common.resource_group_name
  resource_group_location      = local.resource_group_location
  postgres_server_fqdn         = module.common.postgres_server_fqdn
  postgres_server_id           = module.common.postgres_server_id
  tikweb_app_plan_id           = module.common.tikweb_app_plan_id
  tikweb_app_plan_rg_location  = module.common.resource_group_location
  tikweb_app_plan_rg_name      = module.common.resource_group_name
  django_secret_key            = module.keyvault.secrets["tenttiarkisto-django-secret-key"]
  acme_account_key             = module.common.acme_account_key
  root_zone_name               = cloudflare_zone.tenttiarkisto.name
  cloudflare_zone_id           = cloudflare_zone.tenttiarkisto.id
  cloudflare_api_token         = module.keyvault.secrets["cloudflare-api-token"]
}

module "tikjob_storage" {
  source                  = "./modules/recruiting/storage"
  env_name                = "prod"
  resource_group_location = local.resource_group_location
  ghost_db_username       = "tikrekryadmin"
  tikpannu_ip             = local.tikpannu_ip
}

module "tikjob_app" {
  source = "./modules/recruiting/ghost"

  environment        = "prod"
  tikweb_app_plan_id = module.common.tikweb_app_plan_id
  tikweb_rg_name     = module.common.resource_group_name
  tikweb_rg_location = module.common.resource_group_location

  mysql_db_name  = module.tikjob_storage.mysql_db_name
  mysql_fqdn     = module.tikjob_storage.mysql_fqdn
  mysql_username = module.tikjob_storage.mysql_username
  mysql_password = module.tikjob_storage.mysql_password

  storage_account_name = module.tikjob_storage.storage_account_name
  storage_account_key  = module.tikjob_storage.storage_account_key
  storage_share_name   = module.tikjob_storage.storage_share_name

  ghost_mail_host     = "smtp.eu.mailgun.org"
  ghost_mail_port     = 465
  ghost_mail_username = module.keyvault.secrets["tikjob-ghost-mail-username"]
  ghost_mail_password = module.keyvault.secrets["tikjob-ghost-mail-password"]

  acme_account_key = module.common.acme_account_key

  root_zone_name       = cloudflare_zone.tietokilta.name
  subdomain            = "rekry"
  cloudflare_zone_id   = module.cloudflare.zone_id
  cloudflare_api_token = module.keyvault.secrets["cloudflare-api-token"]
}

module "tikjob_tg_bot" {
  source = "./modules/recruiting/tg-bot"

  env_name                   = "prod"
  tikweb_rg_name             = module.common.resource_group_name
  tikweb_rg_location         = local.resource_group_location
  tikweb_app_plan_id         = module.common.tikweb_app_plan_id
  storage_account_name       = module.tikjob_storage.storage_account_name
  storage_account_access_key = module.tikjob_storage.storage_account_key
  bot_token                  = module.keyvault.secrets["tikjob-tg-bot-token"]
  ghost_hook_secret          = module.keyvault.secrets["tikjob-tg-ghost-hook-secret"]
  channel_id                 = "-1001347398697"
}

module "discourse" {
  source = "./modules/discourse"

  root_zone_name     = cloudflare_zone.tietokilta.name
  subdomain          = "vaalit"
  discourse_ip       = local.tikpannu_ip
  cloudflare_zone_id = module.cloudflare.zone_id

  dkim_selector = "mta"
  dkim_key      = "k=rsa; p=MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQCzppfPnLHshnORT2P0C3OBuo80OCsCOpLHQS2txfRq2k+y+P4rocFy4z1H0397Ijy6wKM+VI3qOnc8RzVkaZib8+p08jBf/O/hxTwTkuMrotdIo2zrfBq+T1AaYMj4zNJnPt10+vLptpEA6m0XIWsu7wTRE6WfqHjlHj7CwkhTzwIDAQAB"
}

module "tikpannu" {
  source = "./modules/tikpannu"

  root_zone_name = cloudflare_zone.tietokilta.name
  subdomains = [
    "pannu",
    "analytics",
  ]
  tikpannu_ip        = local.tikpannu_ip
  cloudflare_zone_id = module.cloudflare.zone_id
}
module "invoicing" {
  source = "./modules/invoicing"

  root_zone_name = cloudflare_zone.tietokilta.name
  subdomain      = "laskutus"

  mailgun_api_key         = module.keyvault.secrets["invoice-mailgun-api-key"]
  resource_group_location = local.resource_group_location
  resource_group_name     = module.common.resource_group_name
  app_service_plan_id     = module.common.tikweb_app_plan_id
  acme_account_key        = module.common.acme_account_key
  cloudflare_zone_id      = module.cloudflare.zone_id
  cloudflare_api_token    = module.keyvault.secrets["cloudflare-api-token"]
}

module "pakuvaraus" {
  source = "./modules/pakuvaraus"

  root_zone_name          = cloudflare_zone.tietokilta.name
  subdomain               = "paku"
  postgres_server_fqdn    = module.common.postgres_server_fqdn
  postgres_server_id      = module.common.postgres_server_id
  mailgun_api_key         = module.keyvault.secrets["pakuvaraus-mailgun-api-key"]
  resource_group_location = local.resource_group_location
  resource_group_name     = module.common.resource_group_name
  app_service_plan_id     = module.common.tikweb_app_plan_id
  acme_account_key        = module.common.acme_account_key
  cloudflare_zone_id      = module.cloudflare.zone_id
  cloudflare_api_token    = module.keyvault.secrets["cloudflare-api-token"]
  environment             = "prod"
}

module "registry" {
  source                  = "./modules/registry"
  resource_group_location = local.resource_group_location
  resource_group_name     = module.common.resource_group_name
  app_service_plan_id     = module.common.tikweb_app_plan_id
  postgres_server_id      = module.common.postgres_server_id
  postgres_server_fqdn    = module.common.postgres_server_fqdn
  environment             = "prod"
  root_zone_name          = cloudflare_zone.tietokilta.name
  subdomain               = "rekisteri"
  acme_account_key        = module.common.acme_account_key
  stripe_api_key          = module.keyvault.secrets["registry-stripe-api-key"]
  stripe_webhook_secret   = module.keyvault.secrets["registry-stripe-webhook-secret"]
  cloudflare_zone_id      = module.cloudflare.zone_id
  cloudflare_api_token    = module.keyvault.secrets["cloudflare-api-token"]
}

resource "azurerm_key_vault_secret" "registry_oidc_signing_key" {
  name         = "registry-oidc-signing-key"
  value        = module.registry.oidc_signing_key_pem
  key_vault_id = module.keyvault.keyvault_id
}

resource "azurerm_key_vault_secret" "registry_oidc_cookie_key" {
  name         = "registry-oidc-cookie-key"
  value        = module.registry.oidc_cookie_key
  key_vault_id = module.keyvault.keyvault_id
}

module "oldweb" {
  source               = "./modules/oldweb"
  environment          = "prod"
  postgres_server_fqdn = module.common.postgres_server_fqdn
  postgres_server_id   = module.common.postgres_server_id
  root_zone_name       = cloudflare_zone.tietokilta.name
  subdomain            = "old"
  location             = local.resource_group_location
  cloudflare_zone_id   = module.cloudflare.zone_id
}

module "vaultwarden" {
  environment                          = "prod"
  source                               = "./modules/vaultwarden"
  admin_api_key                        = module.keyvault.secrets["vaultwarden-api-key"]
  app_service_plan_id                  = module.common.tikweb_app_plan_id
  app_service_plan_location            = local.resource_group_location
  app_service_plan_resource_group_name = module.common.resource_group_name
  db_password                          = module.common.postgres_admin_password
  db_username                          = module.common.postgres_admin_username
  db_name                              = "vaultwarden"
  db_host                              = module.common.postgres_server_fqdn
  location                             = local.resource_group_location
  smtp_host                            = "smtp.eu.mailgun.org"
  vaultwarden_smtp_from                = "vault@tietokilta.fi"
  vaultwarden_smtp_username            = module.keyvault.secrets["vaultwarden-smtp-username"]
  vaultwarden_smtp_password            = module.keyvault.secrets["vaultwarden-smtp-password"]
  acme_account_key                     = module.common.acme_account_key
  root_zone_name                       = cloudflare_zone.tietokilta.name
  subdomain                            = "vault"
  cloudflare_zone_id                   = module.cloudflare.zone_id
  cloudflare_api_token                 = module.keyvault.secrets["cloudflare-api-token"]
}

module "github-ci-roles" {
  source = "./modules/github-ci"
  repo_app_service_map = {
    "Tietokilta/web" : [module.web.web_app_id]
    "Tietokilta/laskugeneraattori" : [module.invoicing.invoicing_app_id]
    "Tietokilta/pakuvaraus" : [module.pakuvaraus.pakuvaraus_app_id]
    "Tietokilta/ISOpistekortti" : [module.isopistekortti.app_id]
    "Tietokilta/juvusivu" : [module.juvusivu.juvusivu_app_id]
    "Tietokilta/infra" : [module.status.app_id]
    "Tietokilta/rekisteri" : [module.registry.registry_app_id]
    "Tietokilta/running-challenge" : [module.running_challenge.app_id]
    "Tietokilta/kurssikone" : [module.kurssikone.backend_app_id, module.kurssikone.frontend_app_id]
    "Tietokilta@5850931/ufosits.it@1415781548" : [module.ufositsit.app_id]
  }
}

module "histotik_github_ci" {
  source     = "./modules/github-ci-role"
  repository = "Tietokilta/histotik"
  subject    = "repo:Tietokilta/histotik:environment:production"
  role_assignments = [
    {
      scope                = module.histotik.storage_account_id
      role_definition_name = "Storage Blob Data Contributor"
    }
  ]
}

# The deploy jobs of these repos run in the "production" environment, so their
# OIDC subject is environment-based rather than the branch default.
module "ilmomasiina_github_ci" {
  source     = "./modules/github-ci-role"
  repository = "Tietokilta/ilmomasiina"
  subject    = "repo:Tietokilta/ilmomasiina:environment:production"
  role_assignments = [
    {
      scope                = module.ilmo.app_id
      role_definition_name = "Website Contributor"
    }
  ]
}

# Keep the existing app registration (and so AZURE_CLIENT_ID) from github-ci-roles
moved {
  from = module.github-ci-roles.module.role["Tietokilta/ilmomasiina"]
  to   = module.ilmomasiina_github_ci
}

module "tenttiarkisto_github_ci" {
  source     = "./modules/github-ci-role"
  repository = "Tietokilta/tenttiarkisto"
  subject    = "repo:Tietokilta/tenttiarkisto:environment:production"
  role_assignments = [
    {
      scope                = module.tenttiarkisto.app_id
      role_definition_name = "Website Contributor"
    }
  ]
}

module "rekry_tg_hook_github_ci" {
  source     = "./modules/github-ci-role"
  repository = "Tietokilta/rekry-tg-hook"
  subject    = "repo:Tietokilta/rekry-tg-hook:environment:production"
  role_assignments = [
    {
      scope                = module.tikjob_tg_bot.app_id
      role_definition_name = "Website Contributor"
    }
  ]
}

module "oldweb_github_ci" {
  source     = "./modules/github-ci-role"
  repository = "Tietokilta/oldweb-static"
  subject    = "repo:Tietokilta@5850931/oldweb-static@1431593157:environment:production"
  role_assignments = [
    {
      scope                = module.oldweb.static_site_storage_account_id
      role_definition_name = "Storage Blob Data Contributor"
    },
    {
      # to look up the static website endpoint that the deploy checks
      scope                = module.oldweb.static_site_storage_account_id
      role_definition_name = "Reader"
    }
  ]
}

module "backup_storage_identity" {
  source = "./modules/backup-storage-identity"
}

# Output Azure Client IDs for Each Repository
output "github_actions_azure_client_ids" {
  description = "Mapping of GitHub repositories to their AZURE_CLIENT_ID"
  value = merge(
    module.github-ci-roles.azure_client_ids,
    {
      "Tietokilta/histotik"      = module.histotik_github_ci.client_id
      "Tietokilta/oldweb-static" = module.oldweb_github_ci.client_id
      "Tietokilta/ilmomasiina"   = module.ilmomasiina_github_ci.client_id
      "Tietokilta/tenttiarkisto" = module.tenttiarkisto_github_ci.client_id
      "Tietokilta/rekry-tg-hook" = module.rekry_tg_hook_github_ci.client_id
    }
  )
}

# Output Azure Subscription ID
output "github_actions_azure_subscription_id" {
  description = "AZURE_SUBSCIPTION_ID in Github Actions"
  value       = module.github-ci-roles.azure_subscription_id
}

# Output Azure Tenant ID
output "github_actions_azure_tenant_id" {
  description = "AZURE_TENANT_ID in Github Actions"
  value       = module.github-ci-roles.azure_tenant_id
}

output "backup_azure_client_id" {
  description = "Client ID for the backup service principal."
  value       = module.backup_storage_identity.client_id
}

output "backup_azure_client_secret" {
  description = "Client secret for the backup service principal."
  value       = module.backup_storage_identity.client_secret
  sensitive   = true
}

output "backup_azure_tenant_id" {
  description = "Tenant ID for the backup service principal."
  value       = module.backup_storage_identity.tenant_id
}

module "juvusivu" {
  source                               = "./modules/juvusivu"
  environment                          = "prod"
  app_service_plan_id                  = module.common.tikweb_app_plan_id
  app_service_plan_location            = local.resource_group_location
  app_service_plan_resource_group_name = module.common.resource_group_name
  location                             = local.resource_group_location
  postgres_server_fqdn                 = module.common.postgres_server_fqdn
  postgres_server_id                   = module.common.postgres_server_id
  acme_account_key                     = module.common.acme_account_key
  m0_dns_zone_name                     = cloudflare_zone.muistinnollaus.name
  cloudflare_m0_zone_id                = cloudflare_zone.muistinnollaus.id
  cloudflare_api_token                 = module.keyvault.secrets["cloudflare-api-token"]
}

module "status" {
  source                               = "./modules/status"
  app_service_plan_id                  = module.common.tikweb_app_plan_id
  app_service_plan_location            = local.resource_group_location
  app_service_plan_resource_group_name = module.common.resource_group_name
  location                             = local.resource_group_location
  acme_account_key                     = module.common.acme_account_key
  root_zone_name                       = cloudflare_zone.tietokilta.name
  telegram_token                       = module.keyvault.secrets["status-telegram-token"]
  telegram_channel_id                  = "-1003648545192"
  subdomain                            = "status"
  cloudflare_zone_id                   = module.cloudflare.zone_id
  cloudflare_api_token                 = module.keyvault.secrets["cloudflare-api-token"]
}

module "running_challenge" {
  source                  = "./modules/running-challenge"
  resource_group_location = local.resource_group_location
  resource_group_name     = module.common.resource_group_name
  app_service_plan_id     = module.common.tikweb_app_plan_id
  postgres_server_id      = module.common.postgres_server_id
  postgres_server_fqdn    = module.common.postgres_server_fqdn
  subdomain               = "liikuntahaaste"
  root_zone_name          = cloudflare_zone.tietokilta.name
  acme_account_key        = module.common.acme_account_key
  client_id               = module.keyvault.secrets["running-challenge-client-id"]
  client_secret           = module.keyvault.secrets["running-challenge-client-secret"]
  challenge_start         = "2026-09-30T21:00:00+00:00"
  challenge_end           = "2026-12-31T22:00:00+00:00"
  cloudflare_zone_id      = module.cloudflare.zone_id
  cloudflare_api_token    = module.keyvault.secrets["cloudflare-api-token"]
}

module "isopistekortti" {
  source                  = "./modules/isopistekortti"
  resource_group_location = local.resource_group_location
  resource_group_name     = module.common.resource_group_name
  app_service_plan_id     = module.common.tikweb_app_plan_id
  postgres_server_id      = module.common.postgres_server_id
  postgres_server_fqdn    = module.common.postgres_server_fqdn
  subdomain               = "iso"
  environment             = "prod"
  root_zone_name          = cloudflare_zone.tietokilta.name
  acme_account_key        = module.common.acme_account_key
  cloudflare_zone_id      = module.cloudflare.zone_id
  cloudflare_api_token    = module.keyvault.secrets["cloudflare-api-token"]
}

module "ylikellotus" {
  source             = "./modules/ylikellotus"
  cloudflare_zone_id = cloudflare_zone.ylikellotus.id
}

module "kurssikone" {
  source                  = "./modules/kurssikone"
  environment             = "prod"
  resource_group_name     = module.common.resource_group_name
  resource_group_location = local.resource_group_location
  app_service_plan_id     = module.common.tikweb_app_plan_id
  postgres_server_fqdn    = module.common.postgres_server_fqdn
  postgres_server_id      = module.common.postgres_server_id
  acme_account_key        = module.common.acme_account_key
  root_zone_name          = cloudflare_zone.kurssikone.name
  cloudflare_zone_id      = cloudflare_zone.kurssikone.id
  cloudflare_api_token    = module.keyvault.secrets["cloudflare-api-token"]
  sisu_course_api_key     = module.keyvault.secrets["kurssikone-sisu-api-key"]
  admin_secret            = module.keyvault.secrets["kurssikone-admin-secret"]

  tenttiarkisto_db_name          = module.tenttiarkisto.db_name
  tenttiarkisto_db_user          = module.tenttiarkisto.db_user
  tenttiarkisto_db_password      = module.tenttiarkisto.db_password
  exam_storage_connection_string = module.tenttiarkisto.storage_connection_string
  exam_container                 = module.tenttiarkisto.storage_container_name
}

module "ufositsit" {
  source                  = "./modules/ufositsit"
  environment             = "prod"
  resource_group_name     = module.common.resource_group_name
  resource_group_location = local.resource_group_location
  app_service_plan_id     = module.common.tikweb_app_plan_id
  postgres_server_fqdn    = module.common.postgres_server_fqdn
  postgres_server_id      = module.common.postgres_server_id
  acme_account_key        = module.common.acme_account_key
  root_zone_name          = cloudflare_zone.ufositsit.name
  cloudflare_zone_id      = cloudflare_zone.ufositsit.id
  cloudflare_api_token    = module.keyvault.secrets["cloudflare-api-token"]
  ghcr_token              = module.keyvault.secrets["oldweb-ghcr-access-token"]

  event_start             = "2026-11-12T16:00:00+00:00" # 18:00 in Helsinki
  registration_start      = "2026-10-27T10:00:00+00:00" # 12:00 in Helsinki
  registration_end        = "2026-11-10T21:59:00+00:00" # 23:59 in Helsinki
  payment_due_date        = "2026-11-11"
  max_participants        = 60
  participation_fee_cents = 2000
  contact_telegram        = module.keyvault.secrets["ufositsit-contact-telegram"]
  mobilepay_number        = module.keyvault.secrets["ufositsit-mobilepay-number"]
}

resource "azurerm_key_vault_secret" "ufositsit_admin_password" {
  name         = "ufositsit-admin-password"
  value        = module.ufositsit.admin_password
  key_vault_id = module.keyvault.keyvault_id
}
