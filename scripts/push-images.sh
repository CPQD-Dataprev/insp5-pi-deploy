#!/bin/bash
# =============================================================
# push-images.sh — Tag e push das imagens para o CPQD registry
# Execute este script de uma máquina com acesso à rede CPQD
# =============================================================

set -euo pipefail

REGISTRY="${REGISTRY:-container-register.cpqd.com.br/insp5}"
TAG="${TAG:-latest}"
REGISTRY_USER="${REGISTRY_USER:-hudsonrj28}"

echo "==> Registry: $REGISTRY"
echo "==> Tag: $TAG"
echo ""

# ── Login ─────────────────────────────────────────────────────
echo "==> Autenticando no registry..."
read -s -p "Senha do registry ($REGISTRY_USER): " REGISTRY_PASS
echo ""
echo "$REGISTRY_PASS" | docker login "$(echo $REGISTRY | cut -d/ -f1)" \
  -u "$REGISTRY_USER" --password-stdin

# ── Lista de imagens (local → registry) ──────────────────────
declare -A IMAGES=(
  ["pi_app:latest"]="${REGISTRY}/pi-app:${TAG}"
  ["pi_frontend_new:latest"]="${REGISTRY}/pi-frontend-new:${TAG}"
  ["pi_mcp-postgres:latest"]="${REGISTRY}/pi-mcp-postgres:${TAG}"
)

# ── Opção A: Tag e push das imagens locais ─────────────────
echo ""
echo "==> Opção A: Tag + push das imagens locais..."
for local_img in "${!IMAGES[@]}"; do
  registry_img="${IMAGES[$local_img]}"
  if docker image inspect "$local_img" &>/dev/null; then
    echo "  Tagging $local_img → $registry_img"
    docker tag "$local_img" "$registry_img"
    echo "  Pushing $registry_img ..."
    docker push "$registry_img"
  else
    echo "  AVISO: Imagem local '$local_img' não encontrada. Use Opção B."
  fi
done

# ── Opção B: Carregar de arquivo tar e fazer push ──────────
# Se tiver os arquivos .tar exportados, descomente e use:
#
# for tar_file in images/*.tar; do
#   img_name=$(basename "$tar_file" .tar)
#   echo "==> Carregando $tar_file..."
#   loaded=$(docker load -i "$tar_file" | grep "Loaded image:" | awk '{print $NF}')
#   registry_img="${REGISTRY}/${img_name}:${TAG}"
#   docker tag "$loaded" "$registry_img"
#   docker push "$registry_img"
# done

echo ""
echo "==> Push concluído!"
echo ""
echo "Para atualizar o cluster Kubernetes:"
echo "  kubectl set image deployment/pi-app pi-app=${REGISTRY}/pi-app:${TAG} -n primeira-infancia"
echo "  kubectl set image deployment/pi-frontend-new pi-frontend-new=${REGISTRY}/pi-frontend-new:${TAG} -n primeira-infancia"
echo "  kubectl set image deployment/pi-mcp-postgres pi-mcp-postgres=${REGISTRY}/pi-mcp-postgres:${TAG} -n primeira-infancia"
echo "  kubectl rollout status deployment/pi-app -n primeira-infancia"
