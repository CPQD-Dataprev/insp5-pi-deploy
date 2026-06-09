# C4 — Nível 3: Componentes

## 3.1 Componentes do Backend (Next.js — porta 3000)

```mermaid
%%{init: {'theme': 'base'}}%%
C4Component
  title Backend Next.js 15 — Componentes Internos

  Container_Boundary(app, "Backend / API — Next.js 15") {

    Component(pages, "App Router (Pages)", "Next.js App Router", "Rotas SSR: / · /viver-com-saude · /viver-com-educacao · /viver-com-direitos · /viver-com-dignidade · /converse-com-dados · /metodologia · /download")

    Component(api_indicadores, "API /indicadores", "Route Handler TS", "KPIs nacionais: creche, pré-escola, vacinal, violência, NBF, BPC")

    Component(api_nacional, "API /nacional", "Route Handler TS", "Dados por tipo: saude · educacao · violencia_municipio · dignidade — série temporal e KPIs")

    Component(api_estados, "API /estados", "Route Handler TS", "Dados por UF: saude · educacao · direitos · dignidade + mapa coroplético")

    Component(api_municipios, "API /municipios", "Route Handler TS", "Busca e detalhe de municípios por código IBGE")

    Component(api_mapa, "API /mapa-uf", "Route Handler TS", "GeoJSON enriquecido para coroplético por UF")

    Component(api_geo, "API /municipios-geo", "Route Handler TS", "Proxy IBGE GeoJSON com enriquecimento de nomes do banco")

    Component(api_desag, "API /desagregacao", "Route Handler TS", "Segmentação por raça/cor e sexo — SINASC · SINAN · Censo Escolar")

    Component(api_download, "API /download", "Route Handler TS", "Export CSV/Excel dos dados filtrados")

    Component(api_converse, "API /converse", "Route Handler TS · SSE", "Orquestrador do chat IA: gerencia histórico, chama LLM provider, executa ferramentas MCP, faz streaming SSE")

    Component(queries, "queries.ts", "TypeScript (~150 funções)", "Todas as queries SQL tipadas. Funções: getSaudeNacional · getEducacaoEstado · getViolenciaEstado · getDignidadeMunicipio etc.")

    Component(db, "db.ts", "pg Pool", "Connection pool para PostgreSQL com retry e timeout")

    Component(cache, "cache.ts", "node-cache + Redis", "Wrapper cached(key, ttl, fn) — Redis primeiro, fallback in-memory")

    Component(llm, "llm.ts", "Abstração LLM", "Suporte multi-provider: Bedrock · OpenAI · Anthropic · Ollama · OpenAI-compatible. Configurável via env vars.")
  }

  ContainerDb(postgres, "PostgreSQL 17", "DB")
  Container(redis_c, "Redis 7", "Cache")
  Container(mcp_c, "MCP PostgreSQL", "Ferramentas IA")
  System_Ext(llm_ext, "LLM Provider", "AWS/OpenAI/Ollama...")

  Rel(pages, queries, "Usa para SSR data", "import")
  Rel(api_indicadores, queries, "Chama funções SQL")
  Rel(api_nacional, queries, "Chama funções SQL")
  Rel(api_estados, queries, "Chama funções SQL")
  Rel(api_municipios, queries, "Chama funções SQL")
  Rel(api_mapa, queries, "Chama funções SQL")
  Rel(api_geo, db, "SELECT cod_ibge, nome FROM geo.municipio")
  Rel(api_desag, queries, "Chama funções SQL")
  Rel(api_download, queries, "Chama funções SQL")
  Rel(api_converse, llm, "streamConverse()")
  Rel(api_converse, mcp_c, "callTool() → HTTP POST :3001")

  Rel(queries, cache, "cached(key, ttl, fn)")
  Rel(cache, redis_c, "GET/SET", "TCP :6379")
  Rel(db, postgres, "Pool queries", "TCP :5432")
  Rel(llm, llm_ext, "HTTP/HTTPS", "streaming")
```

## 3.2 Componentes do MCP PostgreSQL (porta 3001)

```mermaid
%%{init: {'theme': 'base'}}%%
C4Component
  title MCP PostgreSQL — Componentes

  Container_Boundary(mcp, "MCP PostgreSQL — Node.js Express") {

    Component(router, "Express Router", "Express.js", "GET /health · GET /tools · POST /tools/call")

    Component(tool_query, "query_database", "Tool Handler", "Valida SQL (bloqueia DDL/DML) · executa SELECT · retorna rows JSON · max 500 linhas")

    Component(tool_tables, "list_tables", "Tool Handler", "Lista todas as tabelas dos schemas: geo · saude · educacao · violencia · protecao_social · indicadores · dim")

    Component(tool_describe, "describe_table", "Tool Handler", "Retorna colunas + tipos + row count de qualquer tabela")

    Component(tool_schema, "get_schema_context", "Tool Handler", "Contexto cacheado do schema com descrições das tabelas principais — usado como system context pela IA")

    Component(security, "SQL Security Guard", "Middleware", "Normaliza SQL para uppercase · bloqueia INSERT/UPDATE/DELETE/DROP/ALTER/TRUNCATE/CREATE/GRANT/REVOKE")

    Component(pool_mcp, "PG Pool", "pg Pool", "max: 5 conexões · idleTimeout: 30s · connectionTimeout: 10s")
  }

  ContainerDb(postgres, "PostgreSQL 17", "DB — somente-leitura lógica")
  Container(app_c, "Backend Next.js", "Caller")

  Rel(app_c, router, "POST /tools/call\n{tool, params}", "HTTP :3001")
  Rel(router, security, "Valida SQL antes de executar")
  Rel(router, tool_query, "tool = query_database")
  Rel(router, tool_tables, "tool = list_tables")
  Rel(router, tool_describe, "tool = describe_table")
  Rel(router, tool_schema, "tool = get_schema_context")
  Rel(tool_query, pool_mcp, "Pool.query(sql)")
  Rel(tool_tables, pool_mcp, "Pool.query()")
  Rel(tool_describe, pool_mcp, "Pool.query()")
  Rel(pool_mcp, postgres, "TCP :5432")
```

## 3.3 Componentes do Frontend Alternativo (React + Vite — porta 3002)

```mermaid
%%{init: {'theme': 'base'}}%%
C4Component
  title Frontend Alternativo React+Vite — Componentes

  Container_Boundary(fe, "Frontend Alternativo — React 18 + Vite") {

    Component(router_fe, "React Router", "react-router-dom v6", "Rotas SPA: / · /viver-com-saude · /viver-com-educacao · /viver-com-direitos · /viver-com-dignidade · /converse · /intersetorial · /download · /metodologia")

    Component(home_fe, "Home", "React Page", "Página inicial com KPIs nacionais, mapa Brasil SVG, resumo 4 eixos")

    Component(saude_fe, "ViverComSaude", "React Page", "3 visões: Nacional · Estadual · Municipal. Gráficos: prematuridade, baixo peso, pré-natal, internações, vacinação. Recharts 2.x")

    Component(educ_fe, "ViverComEducacao", "React Page", "3 visões: creche e pré-escola. Cobertura por raça/cor. Taxa matrícula vs meta")

    Component(dir_fe, "ViverComDireitos", "React Page", "3 visões: SINAN VIVA + Disque 100. Série temporal de notificações e denúncias")

    Component(dig_fe, "ViverComDignidade", "React Page", "3 visões: Bolsa Família + BPC. Beneficiários absolutos e cobertura")

    Component(conv_fe, "ViverComConverse", "React Page", "Chat IA com interface de mensagens, renderização de tabelas markdown, gráficos automáticos (Area/Bar/Line)")

    Component(mapa_fe, "MapaInterativo", "React Component", "Mapa coroplético por UF ou municípios. GeoJSON via API. Coloração por dados reais (HSL). Click → drill-down")

    Component(api_fe, "api/index.js", "HTTP Client", "Funções fetch para todos os endpoints do backend: getSaudeNacional, getViolenciaEstado, getMunicipiosGeo etc.")
  }

  Container(app_c, "Backend Next.js :3000", "API Server")

  Rel(router_fe, home_fe, "route /")
  Rel(router_fe, saude_fe, "route /viver-com-saude")
  Rel(router_fe, educ_fe, "route /viver-com-educacao")
  Rel(router_fe, dir_fe, "route /viver-com-direitos")
  Rel(router_fe, dig_fe, "route /viver-com-dignidade")
  Rel(router_fe, conv_fe, "route /converse")

  Rel(saude_fe, mapa_fe, "modo=nacional|estadual|municipal")
  Rel(dir_fe, mapa_fe, "dadosMunicipios={...}")
  Rel(dig_fe, mapa_fe, "dadosMunicipios={...}")

  Rel(saude_fe, api_fe, "getSaudeNacional/Estado/Municipio()")
  Rel(dir_fe, api_fe, "getViolenciaNacional/Estado()")
  Rel(conv_fe, app_c, "POST /api/converse (SSE)")
  Rel(api_fe, app_c, "GET /api/nacional,/estados,/municipios...", "HTTP :3000")
```
