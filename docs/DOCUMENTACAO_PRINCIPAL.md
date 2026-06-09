# Documentação Técnica — Observatório de Dados da Primeira Infância

**Projeto**: Observatório da Primeira Infância
**Organização**: CPqD — Centro de Pesquisa e Desenvolvimento em Telecomunicações
**Cliente**: Ministério da Gestão e da Inovação em Serviços Públicos (MGI)
**Programa**: Política Nacional Integrada da Primeira Infância (PNIPI)
**Repositório**: `https://bitbucket.cpqd.com.br/scm/insp5/insp5-primeira-infancia.git`
**Data**: Junho 2026

---

## 1. Visão Geral do Sistema

### 1.1 Objetivo

O Observatório de Dados da Primeira Infância é uma plataforma de monitoramento de indicadores sociais para crianças de 0 a 6 anos nos **5.570 municípios brasileiros**, organizado em quatro eixos temáticos e quatro análises intersetoriais.

### 1.2 Componentes

| Componente | Tecnologia | Porta | Função |
|------------|-----------|-------|--------|
| Frontend Principal | Next.js 15 + React 19 | 3000 | UI principal + API REST |
| Frontend Alternativo | React 18 + Vite | 3002 | UI alternativa |
| Banco de Dados | PostgreSQL 17 | 5432 | Armazenamento relacional |
| Cache | Redis 7 | 6380 | Cache de consultas |
| MCP Server | Node.js + Express | 3001 | Chat IA com banco |

### 1.3 Status Operacional

- ✅ 5.570 municípios monitorados (100% de cobertura)
- ✅ ~50 milhões de registros carregados
- ✅ 13 indicadores ativos
- ✅ 9 fontes de dados integradas
- ✅ 30+ anos de série histórica (PNI desde 1994)
- ✅ Dois frontends em produção (portas 3000 e 3002)

---

## 2. Arquitetura Técnica

### 2.1 Diagrama de Componentes

```
┌─────────────────────────────────────────────────────────────────┐
│                    FONTES DE DADOS PÚBLICAS                      │
│  DATASUS · INEP · IBGE · Portal Transparência · MDHC · RNDS    │
└────────────────────────┬────────────────────────────────────────┘
                         │ ETL Python (51 scripts)
                         ▼
┌─────────────────────────────────────────────────────────────────┐
│              PostgreSQL 17 — primeira_infancia                   │
│  geo · dim · saude · educacao · violencia · protecao_social     │
│  nutricao · indicadores (views materializadas)                   │
└────────────┬────────────────────────────────────────────────────┘
             │ queries.ts (~150 funções SQL)
             ▼
┌───────────────────────────────────────┐
│   Redis 7 (cache — TTL 60 min)        │
└───────────────┬───────────────────────┘
                │
        ┌───────┴────────┐
        ▼                ▼
┌──────────────┐  ┌──────────────────┐
│  Next.js 15  │  │  React + Vite    │
│  porta 3000  │  │  porta 3002      │
│  + API REST  │  │  (nginx proxy)   │
└──────────────┘  └──────────────────┘
        │
        ▼
┌──────────────────┐
│  MCP PostgreSQL  │
│  porta 3001      │
│  (Chat IA)       │
└──────────────────┘
```

### 2.2 Schemas do Banco de Dados

#### Schema `geo` — Dimensões Geográficas

```sql
geo.regiao    -- 5 regiões brasileiras
geo.uf        -- 27 unidades federativas
geo.municipio -- 5.570 municípios (cod_ibge, cod_ibge_6, nome, uf_sigla,
              --                   populacao_2022, populacao_0a6_2022, lat, lon)
```

#### Schema `dim` — Dimensões de Negócio

```sql
dim.raca_cor  -- 0=Ignorado, 1=Branca, 2=Preta, 3=Amarela, 4=Parda, 5=Indígena
dim.vacina    -- Imunobiológicos do calendário infantil
dim.cid10     -- Classificação Internacional de Doenças
dim.fonte_dado -- Metadados das fontes (SINASC, SIM, etc.)
```

#### Schema `saude` — Saúde Materno-Infantil

```sql
saude.nascido_vivo           -- Registros SINASC (2015-2024)
saude.obito_infantil         -- Registros SIM (2015-2024)
saude.internacao_infantil    -- Registros SIH (2022-2024)
saude.cobertura_vacinal      -- Agregados PNI por município/ano/vacina
```

#### Schema `educacao` — Educação Infantil

```sql
educacao.censo_escolar_municipio_ano -- Matrículas creche e pré-escola (2015-2024)
```

#### Schema `violencia` — Violência contra Crianças

```sql
violencia.notificacao_viva -- SINAN VIVA (2009-2025)
violencia.disque100        -- Denúncias Ouvidoria (2023-2025)
violencia.disque100_uf_ano -- Série estadual Disque 100 (2011-2025)
```

#### Schema `protecao_social` — Proteção Social

```sql
protecao_social.beneficios_municipio_ano -- NBF/BPC por município/ano (2015-2024)
```

#### Schema `indicadores` — Views Materializadas

```sql
indicadores.pop_faixa_etaria      -- Pop. 0a3, 4a5, 0a5, 0a6 por município
indicadores.pop_faixa_etaria_uf   -- Idem por UF
indicadores.pop_faixa_etaria_br   -- Total Brasil
```

### 2.3 API REST (Next.js — porta 3000)

#### Endpoints

```
GET  /api/health                    Health check (DB + Redis)
GET  /api/readiness                 Readiness probe
GET  /api/indicadores               KPIs por tipo e município
GET  /api/nacional                  Dados nacionais (violencia/saude/educacao/dignidade)
GET  /api/estados                   Dados estaduais por UF
GET  /api/municipios                Busca/detalhe de municípios
GET  /api/municipios-geo            GeoJSON de municípios por UF (proxy IBGE)
GET  /api/mapa-uf                   Dados de mapa por UF
GET  /api/desagregacao              Desagregação por raça/sexo
GET  /api/download                  Export CSV/Excel
POST /api/converse                  Chat IA com banco (SSE streaming)
```

#### Exemplos

```bash
# KPIs nacionais
curl "http://localhost:3000/api/indicadores?tipo=nacional"

# Dados de saúde em São Paulo
curl "http://localhost:3000/api/estados?tipo=saude&uf=SP"

# Dados de violência no município de Aracaju (cod 280030)
curl "http://localhost:3000/api/nacional?tipo=violencia_municipio&cod=280030"

# GeoJSON de municípios do Ceará
curl "http://localhost:3000/api/municipios-geo?uf=CE"
```

---

## 3. Fontes de Dados e Cobertura

### 3.1 Tabela de Cobertura

| Fonte | Sigla | Órgão | Período | Municípios | Registros |
|-------|-------|-------|---------|-----------|----------|
| Sistema de Informações sobre Nascidos Vivos | SINASC | DATASUS/MS | 2015–2024 | 5.570 | ~23 mi |
| Sistema de Informações sobre Mortalidade | SIM | DATASUS/MS | 2015–2024 | 5.474 | ~245k |
| Sistema de Informações Hospitalares | SIH | DATASUS/MS | 2022–2024 | 5.570 | ~5 mi |
| Programa Nacional de Imunizações | PNI | DATASUS/MS | 1994–2022¹ | 5.570 | ~819k |
| Sistema de Vigilância Alimentar e Nutricional | SISVAN | DATASUS/MS | 2022–2023 | 5.570 | ~14 mi |
| Censo Escolar | — | INEP/MEC | 2015–2024 | 5.570 | ~110k |
| Sistema de Informações de Agravos de Notificação Violência | SINAN VIVA | DATASUS/MS | 2009–2025 | 4.499 | ~1,9 mi |
| Ouvidoria Nacional de Direitos Humanos | Disque 100 | MDHC | 2023–2025 | 5.288 | ~4,4 mi |
| Novo Bolsa Família | NBF | Portal Transp./MDS | 2015–2024 | ~5.544 | ~89k |
| Benefício de Prestação Continuada | BPC | Portal Transp./MDS | 2019–2024 | ~5.557 | ~89k |

¹ PNI 2023-2024: cobertura limitada (RNDS incompleto). Usar 2018 como referência (97% cobertura).

### 3.2 Denominadores Populacionais

Todos os indicadores de taxa/cobertura usam o **Censo Demográfico 2022 (IBGE — SIDRA Tabela 9514)**:

| Âmbito | pop_0a3 | pop_4a5 | pop_0a5 | pop_0a6 |
|--------|---------|---------|---------|---------|
| Brasil | 9.975.413 | 5.370.233 | 15.345.646 | 18.117.158 |
| SP | 464.826 | 266.900 | 731.726 | — |

---

## 4. Indicadores e Fórmulas de Cálculo

### 4.1 Eixo Saúde

| # | Indicador | Fonte | Fórmula |
|---|-----------|-------|---------|
| 5 | Pré-natal adequado | SINASC | `(NV com ≥7 consultas / total NV com dado) × 100` |
| 6 | Prematuridade | SINASC | `(NV < 37 semanas / total NV) × 1.000` |
| 7 | Baixo peso ao nascer | SINASC | `(NV < 2.500g / total NV) × 1.000` |
| 8 | Cobertura vacinal | PNI | `(doses aplicadas / pop_alvo) × 100` |
| 9 | Internações hospitalares | SIH | `(internações 0-6 / pop_0a6) × 1.000` |

### 4.2 Eixo Educação

| # | Indicador | Fonte | Fórmula |
|---|-----------|-------|---------|
| 3 | Matrículas creche | Censo Escolar | `(matrículas_creche / pop_0a3) × 100` |
| 4 | Matrículas pré-escola | Censo Escolar | `(matrículas_preescola / pop_4a5) × 100` |

### 4.3 Eixo Direitos

| # | Indicador | Fonte | Fórmula |
|---|-----------|-------|---------|
| 1 | Notificações de violência | SINAN VIVA | `(notificações 0-9 anos / pop_0a6) × 100.000` |
| 2 | Denúncias Disque 100 | Ouvidoria | `(denúncias / pop_0a6) × 100.000` |

### 4.4 Eixo Dignidade

| # | Indicador | Fonte | Fórmula |
|---|-----------|-------|---------|
| 11 | Beneficiários NBF | Portal Transp. | Número absoluto de famílias |
| 12 | Beneficiários BPC | Portal Transp. | Número absoluto de beneficiários |

### 4.5 Regras de Agregação

> **IMPORTANTE**: Para estados e Brasil, NUNCA usar média de taxas municipais.
> Sempre usar `SUM(numeradores) / SUM(denominadores) × fator`.

```sql
-- CORRETO: taxa nacional de prematuridade
SELECT SUM(prematuros)::float / SUM(total_nv) * 1000 AS taxa_prematuridade
FROM saude.nascido_vivo
WHERE ano = 2023;

-- ERRADO: média das taxas municipais
SELECT AVG(taxa_municipal) FROM ...  -- NÃO FAZER
```

---

## 5. Pipeline ETL

### 5.1 Princípios

1. **Idempotência**: `INSERT ... ON CONFLICT DO UPDATE` — re-executar não duplica dados
2. **Incrementalidade**: Detecta gaps automaticamente antes de baixar
3. **Resiliência**: Retry com backoff exponencial, processamento por UF, checkpoints

### 5.2 Scripts por Fonte

| Script | Fonte | Frequência |
|--------|-------|-----------|
| `load_sinasc.py` | SINASC | Anual |
| `load_sim.py` | SIM | Anual |
| `load_sih.py` | SIH | Anual |
| `load_pni.py` / `load_pni_api.py` | PNI | Anual |
| `load_censo_escolar.py` | Censo Escolar | Anual |
| `load_sinan_viol.py` | SINAN VIVA | Anual |
| `load_disque100_municipio.py` | Disque 100 | Semestral |
| `load_nbf_historico.py` | NBF | Mensal |
| `load_bpc_historico.py` | BPC | Mensal |

### 5.3 Orquestrador

```bash
# Verificar status antes de rodar
bash scripts/start_etl.sh --dry-run

# Executar pipeline completo
bash scripts/start_etl.sh

# Logs em tempo real
tail -f logs/etl_$(date +%Y%m%d).log
```

---

## 6. Deploy e Operação

### 6.1 Docker Compose (Ambiente Atual)

```bash
cd /data/pi/PI

# Subir todos os containers
docker-compose up -d

# Status
docker ps --filter name=pi_ --format "table {{.Names}}\t{{.Ports}}\t{{.Status}}"

# Logs
docker logs pi_app --tail=50 -f
docker logs pi_frontend_new --tail=20
```

### 6.2 Reconstruir Frontend Principal

```bash
cd /data/pi/PI/app
docker build -t pi_app:latest .
docker stop pi_app && docker rm pi_app
docker run -d --name pi_app --network pi_network -p 3000:3000 \
  --restart unless-stopped --env-file /data/pi/PI/.env pi_app:latest
```

### 6.3 Reconstruir Frontend Alternativo

```bash
cd /data/pi/PI/frontend_new/pi
npm run build
docker build -t pi_frontend_new:latest .
docker stop pi_frontend_new && docker rm pi_frontend_new
docker run -d --name pi_frontend_new --network pi_network -p 3002:3002 \
  --restart unless-stopped pi_frontend_new:latest
```

### 6.4 Conexão ao Banco

```bash
PG=$(docker ps --filter name=pi_postgres --format "{{.Names}}" | head -1)
docker exec $PG psql -U pi_user -d primeira_infancia
```

### 6.5 Cache Redis

```bash
# Flush cache (forçar recarregamento)
docker exec pi_redis redis-cli FLUSHALL

# Verificar uso
docker exec pi_redis redis-cli INFO memory | grep used_memory_human
```

---

## 7. Backup e Restauração

### 7.1 Criar Backup

```bash
PG=$(docker ps --filter name=pi_postgres --format "{{.Names}}" | head -1)
DATE=$(date +%Y%m%d_%H%M)
docker exec $PG pg_dump -U pi_user -d primeira_infancia \
  --format=custom --compress=9 --no-owner --no-acl \
  -f /tmp/backup_${DATE}.dump
docker cp $PG:/tmp/backup_${DATE}.dump \
  /data/pi/PI/backup/primeira_infancia_${DATE}.dump
```

### 7.2 Restaurar Backup

```bash
pg_restore -U pi_user -d primeira_infancia \
  --no-owner --no-acl -j 4 \
  /data/pi/PI/backup/primeira_infancia_YYYYMMDD.dump
```

### 7.3 Localização dos Backups

- Local: `/data/pi/PI/backup/`
- Cópia externa: `/l/disk0/hudsons/`
- Tag git: `v3.0-pre-frontend-redesign` (commit `6d599cb`)

---

## 8. Repositório e Versionamento

### 8.1 Remotes

| Remote | URL | Uso |
|--------|-----|-----|
| `origin` | GitHub (hudsonrj/primeirainfrancia) | Espelho público |
| `cpqd` | Bitbucket CPQD (INSP5) | Repositório oficial |

### 8.2 Branches

| Branch | Descrição |
|--------|-----------|
| `master` | Branch principal (protegida, requer PR) |
| `feature/INSPCINCO-134-*` | Features ativas |

### 8.3 Padrão de Commits

```
[INSPCINCO-134] Descrição breve da mudança

Detalhes adicionais se necessário.
```

### 8.4 Criar PR via API Bitbucket

```bash
curl -s -u "hudsons:SENHA" \
  "https://bitbucket.cpqd.com.br/rest/api/1.0/projects/INSP5/repos/insp5-primeira-infancia/pull-requests" \
  -H "Content-Type: application/json" -X POST \
  -d '{
    "title": "[INSPCINCO-134] Título do PR",
    "description": "## Resumo\n\n- Mudança 1\n- Mudança 2\n\n## Teste\n\n- [ ] Teste manual",
    "state": "OPEN",
    "fromRef": {"id": "refs/heads/feature/INSPCINCO-134-minha-feature",
                "repository": {"slug": "insp5-primeira-infancia","project": {"key": "INSP5"}}},
    "toRef": {"id": "refs/heads/master",
              "repository": {"slug": "insp5-primeira-infancia","project": {"key": "INSP5"}}},
    "locked": false, "reviewers": []
  }'
```

---

## 9. Monitoramento e Saúde

### 9.1 Health Checks

```bash
# API
curl http://localhost:3000/api/health

# PostgreSQL
docker exec pi_postgres pg_isready -U pi_user

# Redis
docker exec pi_redis redis-cli PING

# Todos os containers
docker ps --filter name=pi_ --format "table {{.Names}}\t{{.Status}}"
```

### 9.2 Indicadores de Saúde

```sql
-- Contagem de registros por fonte
SELECT 'SINASC' as fonte, COUNT(*) FROM saude.nascido_vivo
UNION ALL SELECT 'SIM', COUNT(*) FROM saude.obito_infantil
UNION ALL SELECT 'SINAN', COUNT(*) FROM violencia.notificacao_viva
UNION ALL SELECT 'Disque100', COUNT(*) FROM violencia.disque100;

-- Cobertura temporal SINASC
SELECT ano, COUNT(DISTINCT cod_municipio_res) municipios, COUNT(*) registros
FROM saude.nascido_vivo
GROUP BY ano ORDER BY ano;
```

---

## 10. Histórico de Versões

| Data | Versão | Descrição |
|------|--------|-----------|
| Jun/2026 | 3.1 | Frontend alternativo (React+Vite, porta 3002) + páginas Converse/Download/Metodologia |
| Jun/2026 | 3.0 | Codebase estável pré-redesign (tag `v3.0-pre-frontend-redesign`) |
| Mai/2026 | 2.0 | AppHeader/Footer globais, sidebar de navegação |
| Mai/2026 | 1.5 | Análises intersetoriais, segmentação raça/sexo |
| Abr/2026 | 1.0 | MVP: 4 eixos, 13 indicadores, ETL completo |

---

*CPqD — Centro de Pesquisa e Desenvolvimento em Telecomunicações*
*Ministério da Gestão e da Inovação em Serviços Públicos (MGI)*
*Política Nacional Integrada da Primeira Infância (PNIPI)*
*Junho 2026*
