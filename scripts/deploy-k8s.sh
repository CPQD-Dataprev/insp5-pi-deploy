#!/bin/bash
# =============================================================
# deploy-k8s.sh — Deploy completo no Kubernetes
# =============================================================

set -euo pipefail

NAMESPACE="primeira-infancia"
REGISTRY="${REGISTRY:-container-register.cpqd.com.br/insp5}"
TAG="${TAG:-latest}"

echo "==> Deploy Observatório da Primeira Infância"
echo "==> Namespace: $NAMESPACE | Registry: $REGISTRY | Tag: $TAG"
echo ""

# ── 1. Namespace ─────────────────────────────────────────────
kubectl apply -f kubernetes/namespace.yaml
echo "✓ Namespace criado"

# ── 2. Registry Secret (para pull de imagens privadas) ───────
if [ -z "${REGISTRY_USER:-}" ] || [ -z "${REGISTRY_PASS:-}" ]; then
  echo "AVISO: REGISTRY_USER e REGISTRY_PASS não definidos."
  echo "       Defina as variáveis de ambiente para criar o pull secret."
else
  kubectl create secret docker-registry cpqd-registry-secret \
    --docker-server="$(echo $REGISTRY | cut -d/ -f1)" \
    --docker-username="$REGISTRY_USER" \
    --docker-password="$REGISTRY_PASS" \
    --namespace="$NAMESPACE" \
    --dry-run=client -o yaml | kubectl apply -f -
  echo "✓ Registry secret criado"
fi

# ── 3. ConfigMap ─────────────────────────────────────────────
kubectl apply -f kubernetes/configmap.yaml
echo "✓ ConfigMap aplicado"

# ── 4. Secrets (MANUAL) ──────────────────────────────────────
if kubectl get secret pi-secrets -n "$NAMESPACE" &>/dev/null; then
  echo "✓ Secret pi-secrets já existe"
else
  echo ""
  echo "ATENÇÃO: Secret 'pi-secrets' não encontrado."
  echo "Copie kubernetes/secrets.yaml.example para kubernetes/secrets.yaml,"
  echo "preencha os valores e execute:"
  echo "  kubectl apply -f kubernetes/secrets.yaml"
  echo ""
  read -p "Pressione Enter após criar o secret para continuar..."
fi

# ── 5. Banco de dados ─────────────────────────────────────────
kubectl apply -f kubernetes/postgres/pvc.yaml
kubectl apply -f kubernetes/postgres/statefulset.yaml
kubectl apply -f kubernetes/postgres/service.yaml
echo "✓ PostgreSQL deployado"

# Aguardar PostgreSQL ficar pronto
echo "==> Aguardando PostgreSQL..."
kubectl rollout status statefulset/postgres -n "$NAMESPACE" --timeout=120s

# ── 6. Redis ─────────────────────────────────────────────────
kubectl apply -f kubernetes/redis/
echo "✓ Redis deployado"

# ── 7. MCP PostgreSQL ─────────────────────────────────────────
kubectl apply -f kubernetes/mcp-postgres/
echo "✓ MCP PostgreSQL deployado"

# ── 8. Backend (Next.js) ─────────────────────────────────────
kubectl apply -f kubernetes/app/
echo "✓ Backend deployado"
kubectl rollout status deployment/pi-app -n "$NAMESPACE" --timeout=180s

# ── 9. Frontend alternativo ───────────────────────────────────
kubectl apply -f kubernetes/frontend-new/
echo "✓ Frontend deployado"
kubectl rollout status deployment/pi-frontend-new -n "$NAMESPACE" --timeout=120s

# ── 10. Ingress ───────────────────────────────────────────────
kubectl apply -f kubernetes/ingress.yaml
echo "✓ Ingress aplicado"

# ── Status final ──────────────────────────────────────────────
echo ""
echo "==> Status do deploy:"
kubectl get pods -n "$NAMESPACE" -o wide
echo ""
kubectl get svc -n "$NAMESPACE"
echo ""
kubectl get ingress -n "$NAMESPACE"
echo ""
echo "==> Deploy concluído!"
