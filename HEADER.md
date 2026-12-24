<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform Azure Container App

Azure Container Apps as a map, with revisions, ingress, secrets, scaling and dapr, deployed into a
`libre-devops/container-app-environment/azurerm` managed environment.

[![CI](https://github.com/libre-devops/terraform-azurerm-container-app/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azurerm-container-app/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azurerm-container-app?sort=semver&label=release)](https://github.com/libre-devops/terraform-azurerm-container-app/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azurerm-container-app)](./LICENSE)

---

## Overview

```hcl
module "container_app" {
  source  = "libre-devops/container-app/azurerm"
  version = "~> 5.0"

  resource_group_id = module.rg.ids["rg-ldo-uks-dev-001"]
  location          = "uksouth"
  tags              = module.tags.tags

  container_apps = {
    "ca-ldo-uks-dev-001" = {
      container_app_environment_id = module.container_app_environment.container_app_environment_ids["cae-ldo-uks-dev-001"]

      ingress = { target_port = 80, external_enabled = true }

      template = {
        containers = [{ name = "web", image = "nginx:1.27-alpine", cpu = 0.25, memory = "0.5Gi" }]
      }
    }
  }
}
```

That entry runs nginx behind a public ingress FQDN. Every knob is an explicit override.

- **Apps as a map.** Deploy many apps into one environment in a single call.
- **Revisions and traffic.** `revision_mode` defaults to Single (newest revision takes all
  traffic); set Multiple and use `ingress.traffic_weights` for blue/green splits.
- **Secrets done right.** Define `secrets` from a literal or a Key Vault reference and consume
  them from container env with `secret_name` or from a `registry` with `password_secret_name`,
  so nothing sensitive lives in plain app settings.
- **Scale to zero and back.** `min_replicas`/`max_replicas` plus http, tcp, azure-queue, and
  custom (KEDA) scale rules; the module wires the azure-queue rule's required authentication.
- **The full template.** Multiple containers plus run-to-completion init containers, cpu/memory,
  env, volume mounts, and liveness/readiness/startup probes; ingress with CORS and IP
  restrictions; and dapr.
- **A system identity by default.** Every app gets a system-assigned managed identity, for pulling
  images or reaching Azure services, unless `identity` is set: `{ type = "None" }` for none, or
  `UserAssigned` and `"SystemAssigned, UserAssigned"` with `identity_ids`.
  `identity_principal_ids` maps each app to its system-assigned principal id.

## Upgrading from 5.0.x to 5.1.0

**System-assigned identity.** Every container app now gets a system-assigned managed identity
unless `identity` is set. An existing app that had no identity gets an in-place update that adds
one on the next apply; the app is not replaced. To keep an app without one, set
`identity = { type = "None" }` on it:

```hcl
container_apps = {
  "ca-ldo-uks-prd-001" = {
    identity = { type = "None" }
    # ...
  }
}
```

An app that already sets `identity` plans as it did on 5.0.x. 5.1.0 also checks at plan time what
the provider or Azure refused at apply: `identity.type` must be `None`, `SystemAssigned`,
`UserAssigned` or `"SystemAssigned, UserAssigned"`, and `identity_ids` is required for a
`UserAssigned` type and not allowed for the others.

## Upgrading from 4.x

This release needs azurerm `>= 5.0.0, < 6.0.0`. azurerm 5 registers no resource providers by
default, so the calling stack's provider block should list what it needs, for example
`resource_providers_to_register = ["Microsoft.App"]`.

No input changes: the container app arguments azurerm 5 removed (the probes'
`termination_grace_period_seconds`) were never exposed by this module.

## Examples

- [`examples/minimal`](./examples/minimal) - an environment and one nginx app with external
  ingress, applied, curled, and destroyed in CI.
- [`examples/complete`](./examples/complete) - an app with a secret, an env var sourced from it,
  a liveness probe, an http scale rule with min/max replicas, ingress CORS, and a system-assigned
  identity, on an environment wired to a Log Analytics workspace.

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `https_only` | `azurerm_container_app` | Set `allow_insecure_connections` to false in ingress, or leave it out, so that plain HTTP requests are redirected to HTTPS. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.
