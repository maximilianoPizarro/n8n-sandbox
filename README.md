# n8n-sandbox

Automated infrastructure monitoring workflows for **Red Hat OpenShift Developer Sandbox** using [n8n](https://n8n.io), [OpenShift MCP Server](https://github.com/manstis/openshift-mcp-server), and **IBM Granite AI**.

Each workflow queries the Kubernetes API through the MCP (Model Context Protocol) server, feeds the results to an IBM Granite 3.1 8B model for analysis, and delivers a branded HTML email report.

---

## Architecture

```
┌──────────────┐     ┌────────────────────┐     ┌──────────────────┐     ┌──────────────┐
│   n8n        │────▶│  LiteLLM Proxy     │────▶│  OpenShift MCP   │────▶│  Kubernetes  │
│   Workflow   │     │  + Granite 3.1 8B  │     │  Server          │     │  API         │
│   Engine     │     │  + Qwen 3 8B       │     │  + K8s MCP       │     │              │
└──────┬───────┘     └────────────────────┘     └──────────────────┘     └──────────────┘
       │
       ▼
┌──────────────┐
│  SMTP        │
│  Email       │
│  (Mailpit)   │
└──────────────┘
```

| Component | Description |
|-----------|-------------|
| **n8n** | Workflow automation engine deployed via Helm |
| **LiteLLM** | OpenAI-compatible proxy routing to Granite/Qwen models |
| **OpenShift MCP Server** | MCP server exposing OpenShift/Kubernetes API as tools |
| **K8s MCP Server** | Additional Kubernetes-native MCP tool server |
| **Mailpit** | Lightweight SMTP test server with web UI |

---

## Workflows

### 1. Pod Monitor - AI Agent with MCP Tools
**File:** `workflows/workflow-openshift-pod-monitor-ai-agent.json`

Queries all pods in the namespace via MCP tools, analyzes status with Granite AI (running, pending, CrashLoopBackOff, etc.), and sends an HTML email report with Red Hat branding.

**Trigger:** Manual | **Nodes:** 5 | **AI Model:** Granite 3.1 8B

### 2. Pod Monitor - MCP + Granite + Email
**File:** `workflows/workflow-openshift-pod-monitor.json`

Simplified pod monitoring workflow that directly calls the Kubernetes API for pod listing, uses Granite for reasoning, and sends a branded email report.

**Trigger:** Manual | **Nodes:** 5 | **AI Model:** Granite 3.1 8B

### 3. Deployment Rollout Status
**File:** `workflows/workflow-deployment-rollout-status.json`

Analyzes all Deployments in the namespace: replica health (desired vs available vs ready), rollout strategy, container image versions, and last rollout conditions. Flags deployments with replica mismatches.

**Trigger:** Manual | **Nodes:** 5 | **AI Model:** Granite 3.1 8B

### 4. Resource Quota Monitor
**File:** `workflows/workflow-resource-quota-monitor.json`

Scheduled capacity planning workflow. Checks ResourceQuota usage, LimitRange configs, aggregate resource consumption, top consumers, and PVC utilization. Flags resources above a configurable threshold (default 80%).

**Trigger:** Schedule (every 6 hours) | **Nodes:** 5 | **AI Model:** Granite 3.1 8B

### 5. Security Audit
**File:** `workflows/workflow-security-audit.json`

Performs a namespace security posture assessment: ServiceAccount roles, privilege escalation, SCC usage, NetworkPolicy presence, Secrets audit, resource limits enforcement, and image registry trust. Each finding is classified as PASS, WARNING, or CRITICAL.

**Trigger:** Manual | **Nodes:** 5 | **AI Model:** Granite 3.1 8B

### 6. Route & TLS Expiry Check
**File:** `workflows/workflow-route-tls-expiry-check.json`

Daily check of all Routes and their TLS configuration: termination type, certificate expiry, insecure traffic detection. Also audits Services and their types. Alerts on certificates expiring within a configurable window (default 30 days).

**Trigger:** Schedule (daily) | **Nodes:** 5 | **AI Model:** Granite 3.1 8B

### 7. Event Anomaly Detector
**File:** `workflows/workflow-event-anomaly-detector.json`

Runs every 30 minutes to detect anomalous Kubernetes Events: repeated warnings, OOMKilled, FailedScheduling, image pull errors, etc. Includes a conditional branch that only sends an alert email when anomalies are found.

**Trigger:** Schedule (every 30 min) | **Nodes:** 7 | **AI Model:** Granite 3.1 8B

---

## Prerequisites

- **OpenShift Developer Sandbox** account — [Get one free](https://developers.redhat.com/developer-sandbox)
- **oc CLI** — [Install](https://mirror.openshift.com/pub/openshift-v4/clients/ocp/latest/)
- **Helm 3** — [Install](https://helm.sh/docs/intro/install/)

---

## Deployment

### 1. Login to OpenShift

```bash
oc login --token=<your-token> --server=https://api.<cluster>.openshiftapps.com:6443
```

### 2. Deploy n8n

```bash
./deploy.sh maximilianopizarro5-dev
```

This script:
- Verifies OpenShift login and namespace
- Runs `helm dependency update`
- Installs/upgrades n8n via Helm with `values-sandbox.yaml`
- Waits for the Deployment rollout
- Prints the public Route URL

### 3. Import Workflows

Open the n8n web UI at the Route URL, then:

1. Go to **Workflows** > **Import from File**
2. Select any JSON file from the `workflows/` directory
3. Configure SMTP credentials for email delivery
4. Activate the workflow

---

## Configuration

### Helm Values

The `values-sandbox.yaml` file is pre-configured for Developer Sandbox constraints:

| Setting | Value | Reason |
|---------|-------|--------|
| `securityContext.runAsUser` | `null` | OpenShift assigns random UID |
| `securityContext.runAsGroup` | `null` | Uses namespace UID range |
| `podSecurityContext` | `{}` | No fsGroup (restricted SCC) |
| `main.persistence.storageClass` | `gp3` | Sandbox default StorageClass |
| `main.persistence.size` | `2Gi` | Conservative for sandbox quotas |
| `enableServiceLinks` | `false` | Avoids N8N_PORT env conflict |

### LiteLLM Models

Configured in `litellm-config.yaml`:

| Model Name | Backend | Endpoint |
|------------|---------|----------|
| `granite` | `isvc-granite-31-8b-fp8` | Internal cluster service |
| `qwen3` | `isvc-qwen3-8b-fp8` | Internal cluster service |

### MCP Servers

| Server | URL | Transport |
|--------|-----|-----------|
| OpenShift MCP | `http://openshift-mcp-server:8080/mcp` | HTTP |
| Kubernetes MCP | `http://openshift-mcp-server-k8s-mcp:8085/mcp` | HTTP |

### Email Branding

All workflows send emails with Red Hat corporate branding:
- **Colors:** Red Hat Red (#EE0000), Dark (#151515), Charcoal (#292929)
- **Typography:** Red Hat Display / Red Hat Text
- **Layout:** Header with logos, metadata bar, AI report section, footer
- **From address:** `no-reply@test.com` (configurable per workflow)

---

## Image Analysis

See [`ANALISIS-IMAGENES.md`](ANALISIS-IMAGENES.md) for a detailed comparison of the official n8n Alpine-based image vs a hypothetical RHEL UBI-based image, including performance, security, and compatibility considerations.

**TL;DR:** The official Alpine image works well on Developer Sandbox. A UBI migration is possible but not necessary for this use case.

---

## Project Structure

```
n8n-sandbox/
├── README.md                          # This file
├── ANALISIS-IMAGENES.md               # Image analysis (Alpine vs UBI)
├── deploy.sh                          # One-command deployment script
├── values-sandbox.yaml                # Helm values for Developer Sandbox
├── litellm-config.yaml                # LiteLLM proxy configuration
├── n8n-helm-chart/                    # Helm chart (submodule/clone)
│   ├── Chart.yaml
│   ├── templates/
│   └── ...
└── workflows/
    ├── workflow-openshift-pod-monitor-ai-agent.json
    ├── workflow-openshift-pod-monitor.json
    ├── workflow-deployment-rollout-status.json
    ├── workflow-resource-quota-monitor.json
    ├── workflow-security-audit.json
    ├── workflow-route-tls-expiry-check.json
    └── workflow-event-anomaly-detector.json
```

---

## License

This project is provided as-is for demonstration purposes on Red Hat OpenShift Developer Sandbox.

n8n is licensed under [Sustainable Use License](https://github.com/n8n-io/n8n/blob/master/LICENSE.md). IBM Granite models are licensed under [Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0).
