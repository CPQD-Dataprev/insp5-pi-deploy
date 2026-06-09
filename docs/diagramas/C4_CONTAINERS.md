# C4 — Nível 2: Containers

> Detalhe dos processos/containers que compõem o sistema.

```mermaid
%%{init: {'theme': 'base'}}%%
C4Container
  title Observatório da Primeira Infância — Containers

  Person(usuario, "Usuário", "Gestor, pesquisador ou cidadão")

  System_Boundary(obs, "Observatório da Primeira Infância") {

    Container(app, "Backend / API", "Next.js 15 · TypeScript · React 19", "Servidor web com SSR, API REST completa, proxy GeoJSON, SSE para chat IA. Porta 3000")

    Container(frontend, "Frontend Alternativo", "React 18 · Vite · nginx", "SPA com mapas coropléticos, gráficos Recharts, 4 eixos temáticos. Porta 3002")

    Container(mcp, "MCP PostgreSQL", "Node.js · Express", "Servidor de ferramentas para IA: query_database, list_tables, describe_table, get_schema_context. Porta 3001")

    Container(redis, "Cache", "Redis 7", "Cache de queries SQL com TTL 30–60 min. Porta 6379 (ext: 6380)")

    ContainerDb(postgres, "Banco de Dados", "PostgreSQL 17", "~50 milhões de registros. Schemas: geo · saude · educacao · violencia · protecao_social · nutricao · indicadores · dim. Porta 5432")
  }

  System_Ext(llm, "LLM Provider", "AWS Bedrock · OpenAI · Anthropic\nOllama · qualquer API OpenAI-compatible")
  System_Ext(ibge_geo, "IBGE API", "GeoJSON de municípios por UF")

  Rel(usuario, app, "Acessa UI e API", "HTTPS :3000")
  Rel(usuario, frontend, "Acessa UI alternativa", "HTTPS :3002")

  Rel(app, postgres, "Queries SQL (read-write)", "TCP :5432 · queries.ts")
  Rel(app, redis, "Cache get/set", "TCP :6379")
  Rel(app, mcp, "Executa ferramentas IA", "HTTP :3001 · JSON")
  Rel(app, ibge_geo, "Busca GeoJSON (proxy)", "HTTPS")
  Rel(app, llm, "Chat Converse — streaming", "HTTPS · SSE")

  Rel(frontend, app, "Consome API REST", "HTTP :3000")

  Rel(mcp, postgres, "Queries somente-leitura", "TCP :5432")
```

## Responsabilidades por Container

| Container | Tecnologia | Porta | Responsabilidade Principal |
|-----------|-----------|-------|---------------------------|
| **Backend/API** | Next.js 15 + TS | 3000 | SSR · API REST · proxy IBGE · orquestração chat IA |
| **Frontend Alt.** | React 18 + Vite | 3002 | UI com mapas, gráficos e navegação temática |
| **MCP PostgreSQL** | Node.js + Express | 3001 | Bridge IA ↔ banco: SQL seguro somente-leitura |
| **PostgreSQL** | PG 17 | 5432 | Armazenamento de ~50M registros, 8 schemas |
| **Redis** | Redis 7 | 6380 | Cache de queries (evita reprocessamento SQL pesado) |

## Fluxo de uma Requisição de Chat

```
Browser → POST /api/converse
  → app/route.ts: monta histórico + system prompt
  → LLM Provider: envia mensagem (streaming SSE)
  → [se tool_use] → POST http://mcp:3001/tools/call
    → MCP: executa SQL no PostgreSQL (somente-leitura)
    → MCP: retorna resultado JSON
  → LLM Provider: sintetiza resposta com dados
  → Browser: recebe texto + metadados via SSE chunks
```
