policytest {
  targets = ["container_app.policy.hcl"]
}

# What the module builds when an ingress gives only its target port.
resource "azurerm_container_app" "module_defaults" {
  attrs = {
    ingress = [{ allow_insecure_connections = false }]
  }
}

# A worker with no ingress takes no requests at all.
resource "azurerm_container_app" "no_ingress" {
  attrs = {
    ingress = []
  }
}

resource "azurerm_container_app" "insecure_connections_allowed" {
  expect_failure = true
  attrs = {
    ingress = [{ allow_insecure_connections = true }]
  }
}
