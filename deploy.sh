#!/bin/bash
set -euo pipefail

NAMESPACE="${1:-maximilianopizarro5-dev}"
RELEASE_NAME="n8n"
CHART_DIR="./n8n-helm-chart"
VALUES_FILE="./values-sandbox.yaml"

echo "=== n8n Deployment on OpenShift Developer Sandbox ==="
echo "Namespace: ${NAMESPACE}"
echo ""

echo "[1/5] Verifying OpenShift login..."
oc whoami || { echo "ERROR: Not logged in. Run: oc login --token=<token> --server=<server>"; exit 1; }
oc project "${NAMESPACE}" || { echo "ERROR: Cannot switch to namespace ${NAMESPACE}"; exit 1; }
echo ""

echo "[2/5] Updating Helm dependencies..."
cd "${CHART_DIR}"
helm dependency update .
cd ..
echo ""

echo "[3/5] Deploying n8n..."
if helm status "${RELEASE_NAME}" -n "${NAMESPACE}" &>/dev/null; then
    echo "Release exists, upgrading..."
    helm upgrade "${RELEASE_NAME}" "${CHART_DIR}" -f "${VALUES_FILE}" -n "${NAMESPACE}"
else
    echo "Fresh install..."
    helm install "${RELEASE_NAME}" "${CHART_DIR}" -f "${VALUES_FILE}" -n "${NAMESPACE}"
fi
echo ""

echo "[4/5] Waiting for pod to be ready..."
sleep 5
oc rollout status deployment/${RELEASE_NAME} -n "${NAMESPACE}" --timeout=120s
echo ""

echo "[5/5] Getting access URL..."
ROUTE_HOST=$(oc get route ${RELEASE_NAME} -n "${NAMESPACE}" -o jsonpath='{.spec.host}' 2>/dev/null || echo "")
if [ -n "${ROUTE_HOST}" ]; then
    echo ""
    echo "============================================"
    echo " n8n is available at:"
    echo " https://${ROUTE_HOST}"
    echo "============================================"
else
    echo "No route found. Access via port-forward:"
    echo "  oc port-forward svc/${RELEASE_NAME} 5678:5678 -n ${NAMESPACE}"
    echo "  Then open: http://localhost:5678"
fi

echo ""
echo "To scale up MCP server components:"
echo "  oc scale deployment openshift-mcp-server --replicas=1"
echo "  oc scale deployment openshift-mcp-server-k8s-mcp --replicas=1"
echo "  oc scale deployment openshift-mcp-server-litellm --replicas=1"
echo "  oc scale deployment openshift-mcp-server-litellm-db --replicas=1"
echo ""
echo "To import the workflow, go to n8n UI > Workflows > Import from File"
echo "  Use: workflow-openshift-pod-monitor-ai-agent.json"
