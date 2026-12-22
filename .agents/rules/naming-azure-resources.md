---
paths:
  - ".github/workflows/**"
  - "**/INFRA.md"
  - "scripts/azure-setup/**"
---

# Azure Resource Naming Convention

```
{region}{region-suffix}{env}{app-prefix}{resource-type}{index}      e.g. euwp{prefix}azf01
```

| Segment | Values | Notes |
|---|---|---|
| `region` + `region-suffix` | `eu` + `w` | West Europe |
| `region` | `itn` | Italy North (no suffix) |
| `region` + `region-suffix` | `dk` + `e` | Denmark East |
| `env` | `d` dev, `p` prod | |
| `app-prefix` | `{prefix}` | the project's code — `CLAUDE.md` *Placeholders* |
| `resource-type` | the acronym table below | lowercase |
| `index` | `01`, `02`… | per type, per environment; gaps are fine — never renumber |

**Dev is the exception.** Every existing dev resource is `eudw…` — `env` placed before the
region-suffix, a recorded mistake. **Never rename one.** A **new** dev resource uses the corrected
order, `euwd…`, so dev mixes both prefixes until it is re-provisioned. The
dev resource group, `{dev-rg}` (`scripts/azure-setup/env.sh:55`), predates the scheme.

```
✅ a new dev storage account     euwd{prefix}sta03
❌ same, legacy order            eudw{prefix}sta03
❌ free-form                     {prefix}-dev-storage
```

## Resource type acronyms

| Acronym | Azure resource type |
|---|---|
| `rsg` | Resource Group |
| `azf` | Function App |
| `sta` | Storage Account |
| `umi` | User-Assigned Managed Identity |
| `swa` | Static Web App |
| `aai` | Application Insights |
| `law` | Log Analytics workspace |
| `sql` | Azure SQL Server |
| `sqldb` | Azure SQL Database |
| `spn` | App Registration / Service Principal — CD identities only |
| `kv` | Key Vault |
| `cr` | Container Registry |
| `aca` | Container App |
| `acj` | Container Apps job |
| `cae` | Container Apps environment |
| `psql` | Azure Database for PostgreSQL Flexible Server |
| `vnt` | Virtual network |
| `snt` | Subnet |

A type not listed — an App Service for a future ASP.NET Core host, say — gets its acronym in the PLAN
or PR that proposes the resource.

**Not covered by the scheme:**
- **Authentication app registrations** (SPA sign-in, API audience, an AI agent's client) are not Azure
  infrastructure: they live in the sign-in tenant, which has no region, subscription or resource group,
  so they take a functional name, `{brand}-<purpose>-<env>`:
  - `<purpose>` — `spa`, `api`, or `agent-<client>` (e.g. `agent-claude`);
  - `<env>` — spelled out, `dev` or `prod`: the scheme's one-letter `d`/`p` exist for name-length limits,
    and these names have none;
  - e.g. `{brand}-spa-prod`, `{brand}-api-dev`, `{brand}-agent-claude-prod`.

  Never name one `…spnNN` — that conflates an auth identity with a CD identity
  (`stack-github-actions.md §2`). A rename is safe: sign-in, tokens and user flows reference the client
  id, never the name — but a script that finds a registration by name changes in the same PR.
- **Monitor artifacts** — the action group and the workbook's display name — use
  `<envprefix>{prefix}-<descriptor>`, e.g. `euwp{prefix}-oncall` (`env.sh:30`). A workbook's resource
  name must be a UUID.
- **Names Azure generates** — the dev Consumption (`Y1`) plan `ASP-{dev-rg}-…`, the *Failure
  Anomalies* alert rules — stay as created.

## Rules

- **[STRICT] Name it before provisioning it.** Propose the name in the PLAN or PR and get approval
  before running `az`. Then add its row to **`docs/INFRA.md §2`**, the resource map, and its default
  to **`scripts/azure-setup/env.sh`**, which the scripts read.
- **[STRICT] A runtime identity and a CD identity are always separate — one CD SPN per environment.**
  The UAMI holds only access roles: Storage Blob Delegator and Blob/Queue/Table/File data roles on its
  environment's storage, and `db_datareader` + `db_datawriter` on SQL (`uami-roles.sh`, SQL in `assign-roles.sh`). The SPN holds
  `Reader` on the subscription and `Website Contributor` on its own environment's Function App
  (`provision-cd-identity.sh:131`–`:132`). Never grant a deployment role to a UAMI, and never share an
  SPN across environments. Full taxonomy: `stack-github-actions.md §2`.
