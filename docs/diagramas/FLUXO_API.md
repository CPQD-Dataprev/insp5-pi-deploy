# Fluxo da API REST

## Ciclo de Vida de uma Requisição

```mermaid
sequenceDiagram
    participant Browser
    participant NextJS as Next.js Route Handler
    participant Cache as cache.ts (Redis + in-memory)
    participant Queries as queries.ts
    participant PG as PostgreSQL 17

    Browser->>+NextJS: GET /api/estados?tipo=saude&uf=SP

    NextJS->>NextJS: Valida parâmetros (tipo, uf)
    NextJS->>+Cache: cached("saude_estado_SP", 3600, fn)

    alt Cache HIT
        Cache-->>NextJS: Retorna dados cacheados
        Note over Cache: TTL: 30-60 min dependendo do endpoint
    else Cache MISS
        Cache->>+Queries: getViolenciaEstado("SP") ou getSaudeEstado("SP")
        Queries->>+PG: Executa SQL parametrizado
        Note over PG: Pool de conexões pg\nmax: 10 conexões simultâneas
        PG-->>-Queries: ResultSet tipado
        Queries-->>-Cache: Dados processados
        Cache->>Cache: SET key → valor (TTL)
        Cache-->>NextJS: Retorna dados frescos
    end

    NextJS-->>-Browser: JSON response\n+ Cache-Control header
```

## Mapa Completo dos Endpoints

```mermaid
mindmap
  root((API REST\nlocalhost:3000))
    Saúde
      /api/nacional?tipo=saude
        KPIs nacionais prematuridade/baixo-peso/pré-natal
        Série temporal por ano 2015-2024
        Mapa UF com taxa por 100k
      /api/estados?tipo=saude&uf=XX
        KPIs da UF vs Brasil
        Série temporal estadual
        Top 10 municípios
      /api/municipios?cod=XXXXXX
        KPIs do município
        Comparativo com UF e Brasil
    Educação
      /api/nacional?tipo=educacao
        Cobertura creche/pré-escola nacional
        Série 2015-2024
      /api/estados?tipo=educacao&uf=XX
        Cobertura estadual por etapa
        Desagregação raça/cor
    Direitos
      /api/nacional?tipo=violencia
        Notificações SINAN nacionais
        Denúncias Disque 100
      /api/estados?tipo=direitos&uf=XX
        Série estadual vs referência Brasil
    Dignidade
      /api/nacional?tipo=dignidade
        Beneficiários NBF e BPC nacionais
      /api/estados?tipo=dignidade&uf=XX
        Cobertura estadual
    Geo
      /api/municipios-geo?uf=XX
        GeoJSON municípios com nome enriquecido do banco
      /api/mapa-uf?tipo=X
        Dados coropléticos por UF
    Utilitários
      /api/indicadores?tipo=nacional
        Todos os KPIs em uma chamada
      /api/desagregacao?tipo=X&uf=XX
        Segmentação raça/cor e sexo
      /api/download?tipo=X&uf=XX&fmt=csv
        Export CSV/Excel
    IA
      POST /api/converse
        Streaming SSE do chat
    Sistema
      /api/health
        Status DB + Redis
      /api/readiness
        Probe para k8s
```

## Fluxo de Cache em Camadas

```mermaid
flowchart TD
    A[Requisição] --> B{Redis disponível?}
    B -->|Sim| C{Chave existe\nno Redis?}
    B -->|Não| E{Chave existe\nin-memory?}
    C -->|HIT| D[Retorna do Redis\nTTL restante]
    C -->|MISS| F[Executa query SQL]
    E -->|HIT| G[Retorna in-memory]
    E -->|MISS| F
    F --> H[Salva no Redis\nTTL configurado]
    H --> I[Salva in-memory\ncomo fallback]
    I --> J[Retorna resultado]

    style D fill:#c8e6c9
    style G fill:#c8e6c9
    style F fill:#fff3e0
```

## TTLs por Endpoint

| Endpoint | TTL (Redis) | Justificativa |
|----------|------------|---------------|
| `/api/health` | Sem cache | Sempre fresco |
| `/api/municipios?busca=X` | 300s | Busca textual |
| `/api/indicadores` | 3600s | Dados anuais estáveis |
| `/api/nacional` | 3600s | Dados anuais |
| `/api/estados` | 3600s | Dados anuais |
| `/api/municipios-geo` | 86400s | GeoJSON raramente muda |
| `/api/desagregacao` | 3600s | Dados anuais |
| `/api/download` | 600s | Baixo custo de regeneração |

## Tratamento de Erros

```mermaid
flowchart LR
    E1[Erro de DB\nconexão timeout] --> R1[HTTP 503\n+ retry-after: 30]
    E2[Parâmetro inválido\ntipo ou uf desconhecido] --> R2[HTTP 400\n+ mensagem descritiva]
    E3[Município não encontrado] --> R3[HTTP 404\n+ lista de sugestões]
    E4[Erro interno\nstack trace em dev] --> R4[HTTP 500\n+ id do erro em prod]
    E5[Cache indisponível\nRedis down] --> R5[Continua sem cache\ndegradação graciosa]
```
