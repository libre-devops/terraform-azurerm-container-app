# How a container app takes its traffic. In an HCP Terraform or Terraform Enterprise policy set this policy
# checks every azurerm_container_app in a plan, whichever module or resource block it comes from.
policy {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.0.0, < 6.0.0"
    }
  }
}

resource_policy "azurerm_container_app" "https_only" {
  enforcement_level = "advisory"

  enforce {
    # An app with no ingress takes no requests, so it passes.
    condition     = core::alltrue([for ingress in attrs.ingress : ingress.allow_insecure_connections == false])
    error_message = "Set allow_insecure_connections to false in ingress, or leave it out, so that plain HTTP requests are redirected to HTTPS."
  }
}
