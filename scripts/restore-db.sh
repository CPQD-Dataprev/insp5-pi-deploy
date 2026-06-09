#!/bin/bash
# =============================================================
# restore-db.sh — Restaura o banco de dados PostgreSQL
# O dump está disponível como GitHub Release Asset
# =============================================================

set -euo pipefail

DUMP_FILE="${1:-primeira_infancia.dump}"
PG_HOST="${POSTGRES_HOST:-localhost}"
PG_PORT="${POSTGRES_PORT:-5432}"
PG_DB="${POSTGRES_DB:-primeira_infancia}"
PG_USER="${POSTGRES_USER:-pi_user}"

echo "==> Restaurando banco: $PG_DB em $PG_HOST:$PG_PORT"
echo "==> Dump: $DUMP_FILE"
echo ""

if [ ! -f "$DUMP_FILE" ]; then
  echo "ERRO: Arquivo '$DUMP_FILE' não encontrado."
  echo ""
  echo "Baixe o dump do GitHub Release:"
  echo "  https://github.com/CPQD-Dataprev/insp5-primeira-infancia/releases/latest"
  echo ""
  echo "Ou use wget/curl:"
  echo "  wget -O primeira_infancia.dump \\"
  echo "    https://github.com/CPQD-Dataprev/insp5-primeira-infancia/releases/download/v1.0/primeira_infancia.dump"
  exit 1
fi

# ── Verificar se PostgreSQL está acessível ────────────────────
pg_isready -h "$PG_HOST" -p "$PG_PORT" -U "$PG_USER" -d "$PG_DB" || {
  echo "ERRO: PostgreSQL não está disponível em $PG_HOST:$PG_PORT"
  exit 1
}

# ── Restaurar ─────────────────────────────────────────────────
echo "==> Iniciando restauração (pode levar alguns minutos)..."
pg_restore \
  -h "$PG_HOST" \
  -p "$PG_PORT" \
  -U "$PG_USER" \
  -d "$PG_DB" \
  --no-owner \
  --no-acl \
  -j 4 \
  --verbose \
  "$DUMP_FILE" 2>&1 | tee restore.log

echo ""
echo "==> Restauração concluída! Log em restore.log"
echo ""
echo "==> Verificando contagens:"
PGPASSWORD="${POSTGRES_PASSWORD}" psql -h "$PG_HOST" -p "$PG_PORT" \
  -U "$PG_USER" -d "$PG_DB" -c "
SELECT
  'SINASC'   AS fonte, COUNT(*) FROM saude.nascido_vivo
UNION ALL SELECT 'SIM',   COUNT(*) FROM saude.obito_infantil
UNION ALL SELECT 'SIH',   COUNT(*) FROM saude.internacao_infantil
UNION ALL SELECT 'SINAN', COUNT(*) FROM violencia.notificacao_viva
UNION ALL SELECT 'Disque100', COUNT(*) FROM violencia.disque100
UNION ALL SELECT 'Censo Escolar', COUNT(*) FROM educacao.censo_escolar_municipio_ano
UNION ALL SELECT 'Municípios', COUNT(*) FROM geo.municipio
ORDER BY 1;
"
