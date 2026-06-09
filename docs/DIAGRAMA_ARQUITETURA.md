# Diagrama de Arquitetura — Observatório da Primeira Infância

## Visão Geral do Sistema

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         FONTES DE DADOS PÚBLICAS                            │
│                                                                             │
│  DATASUS (SINASC·SIM·SIH·PNI·SINAN)  INEP (Censo Escolar)                 │
│  IBGE (Censo Demográfico 2022)         MDHC (Disque 100)                   │
│  Portal Transparência (NBF/BPC)        RNDS (PNI 2023-2024)                │
└──────────────────────────┬──────────────────────────────────────────────────┘
                           │  ETL Python (51 scripts)
                           │  Pandas · PySUS · psycopg2
                           ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                  PostgreSQL 17 — banco: primeira_infancia                   │
│                                                                             │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────────────┐│
│  │   geo    │ │  saude   │ │educacao  │ │violencia │ │ protecao_social  ││
│  │ 5.570    │ │ SINASC   │ │  Censo   │ │  SINAN   │ │    NBF · BPC     ││
│  │municípios│ │ SIM·SIH  │ │ Escolar  │ │ Disque100│ │                  ││
│  │  27 UFs  │ │   PNI    │ │  IDEB    │ │  Atlas   │ │                  ││
│  └──────────┘ └──────────┘ └──────────┘ └──────────┘ └──────────────────┘│
│                                                                             │
│  ┌──────────────────────────────────────────────────────────────────────┐  │
│  │  indicadores (views materializadas)  ·  nutricao (SISVAN)           │  │
│  └──────────────────────────────────────────────────────────────────────┘  │
│                                                                             │
│  ~50 milhões de registros  ·  13 indicadores ativos  ·  5.570 municípios  │
└───────────────────────────────┬─────────────────────────────────────────────┘
                                │  ~150 funções SQL (queries.ts)
                                ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                    Redis 7 — Cache (TTL 30-60 min)                          │
└─────────────────────────────────┬───────────────────────────────────────────┘
                                  │
          ┌───────────────────────┼──────────────────────────┐
          ▼                       ▼                          ▼
┌──────────────────┐   ┌──────────────────────┐   ┌──────────────────┐
│   Next.js 15     │   │  MCP PostgreSQL       │   │  React 18 + Vite │
│  (TypeScript)    │   │  (Node.js + Express)  │   │  (Frontend Alt.) │
│  porta 3000      │   │  porta 3001           │   │  porta 3002      │
│  API REST        │   │  Chat IA tools        │   │  nginx proxy     │
│  + SSR           │   │  query_database       │   │                  │
└──────────┬───────┘   └──────────┬────────────┘   └──────────────────┘
           │                      │
           ▼                      ▼
┌──────────────────────────────────────────────────────────────────────────┐
│                    AWS Bedrock (Claude Sonnet 4.6)                        │
│                    Endpoint: bedrock-runtime.us-east-1.amazonaws.com     │
│                    Uso: Chat IA "Converse com os Dados"                  │
└──────────────────────────────────────────────────────────────────────────┘
```

## Arquitetura de Alta Disponibilidade (Kubernetes)

```
                          ┌──────────────────┐
                          │    Ingress NGINX  │
                          │   (Load Balancer) │
                          └────────┬─────────┘
                                   │
              ┌────────────────────┼──────────────────┐
              ▼                    ▼                   ▼
     ┌─────────────────┐  ┌──────────────────┐  (interno)
     │  app-service    │  │frontend-new-svc  │
     │  ClusterIP:3000 │  │  ClusterIP:3002  │
     └────────┬────────┘  └────────┬─────────┘
              │                    │
    ┌─────────┴──────┐   ┌─────────┴──────┐
    │ pi-app pod [1] │   │frontend pod [1]│
    │ pi-app pod [2] │   │frontend pod [2]│  ← 2 réplicas mínimo
    │ pi-app pod [3] │   │                │  ← HPA: até 6/5
    └────────┬───────┘   └────────────────┘
             │
    ┌────────┴────────────────────┐
    ▼                             ▼
┌──────────────────┐  ┌───────────────────────┐
│  postgres-svc    │  │   redis-service        │
│  (StatefulSet)   │  │   ClusterIP:6379       │
│  PVC: 50Gi       │  └───────────────────────┘
└──────────────────┘
             │
    ┌────────┴────────────┐
    │  mcp-postgres-svc   │
    │  2 réplicas         │
    └─────────────────────┘
```

## Endpoints da API REST (porta 3000)

| Endpoint | Método | Descrição |
|----------|--------|-----------|
| `/api/health` | GET | Health check (DB + Redis) |
| `/api/readiness` | GET | Readiness probe |
| `/api/indicadores` | GET | KPIs por tipo e município |
| `/api/nacional` | GET | Dados nacionais (violencia/saude/educacao/dignidade) |
| `/api/estados` | GET | Dados estaduais por UF |
| `/api/municipios` | GET | Busca e detalhe de municípios |
| `/api/municipios-geo` | GET | GeoJSON de municípios por UF (proxy IBGE) |
| `/api/mapa-uf` | GET | Dados de mapa coroplético por UF |
| `/api/desagregacao` | GET | Segmentação por raça/sexo |
| `/api/download` | GET | Export CSV/Excel |
| `/api/converse` | POST | Chat IA com banco (SSE streaming) |

## Eixos Temáticos e Indicadores

| # | Indicador | Eixo | Fonte | Cobertura |
|---|-----------|------|-------|-----------|
| 1 | Notificações SINAN VIVA | Direitos | SINAN | 2009–2025 |
| 2 | Denúncias Disque 100 | Direitos | MDHC | 2011–2025 |
| 3 | Matrículas creche | Educação | INEP | 2015–2024 |
| 4 | Matrículas pré-escola | Educação | INEP | 2015–2024 |
| 5 | Pré-natal adequado | Saúde | SINASC | 2015–2024 |
| 6 | Prematuridade | Saúde | SINASC | 2015–2024 |
| 7 | Baixo peso ao nascer | Saúde | SINASC | 2015–2024 |
| 8 | Cobertura vacinal | Saúde | PNI | 1994–2022 |
| 9 | Internações hospitalares | Saúde | SIH | 2022–2024 |
| 11 | Beneficiários Bolsa Família | Dignidade | Portal Transp. | 2015–2024 |
| 12 | Beneficiários BPC | Dignidade | Portal Transp. | 2019–2024 |

## Volumes de Dados

| Fonte | Registros | Anos |
|-------|-----------|------|
| SINASC | ~23 milhões | 2015–2024 |
| SIM | ~245 mil | 2015–2024 |
| SIH | ~5 milhões | 2022–2024 |
| PNI | ~819 mil agregados | 1994–2022 |
| SISVAN | ~14 milhões | 2022–2023 |
| Censo Escolar | ~110 mil agregados | 2015–2024 |
| SINAN VIVA | ~1,9 milhões | 2009–2025 |
| Disque 100 | ~4,4 milhões | 2023–2025 |
| NBF + BPC | ~178 mil agregados | 2015–2024 |
| **Total** | **~50 milhões** | **30+ anos** |
