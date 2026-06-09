# Fluxo do Chat IA — "Converse com os Dados"

## Loop Agêntico Completo

```mermaid
sequenceDiagram
    actor User as Usuário
    participant UI as Chat UI (Browser)
    participant Route as /api/converse (SSE)
    participant LLM as llm.ts (Provider Abstraction)
    participant Provider as LLM Provider\n(Bedrock/OpenAI/Ollama...)
    participant MCP as MCP PostgreSQL :3001
    participant PG as PostgreSQL

    User->>UI: "Qual município tem maior taxa de prematuridade em SP?"
    UI->>+Route: POST /api/converse\n{message, history, cod_municipio?}

    Route->>Route: Monta system prompt\ncom schema do banco
    Route->>LLM: streamConverse(messages, tools)
    LLM->>+Provider: POST /converse ou /chat/completions\n(streaming habilitado)

    loop Até stopReason ≠ tool_use (max 6 iterações)
        alt LLM quer dados
            Provider-->>LLM: event: tool_use\ntool: query_database\ninput: {sql: "SELECT ..."}
            LLM-->>Route: ToolUseEvent
            Route-->>UI: SSE: {"type":"tool_call","name":"query_database","sql":"..."}
            Note over UI: Mostra "🔍 Consultando banco..."

            Route->>+MCP: POST /tools/call\n{tool: "query_database", params: {sql}}
            MCP->>MCP: Valida SQL (bloqueia DDL)
            MCP->>+PG: SELECT ...
            PG-->>-MCP: ResultSet (max 500 linhas)
            MCP-->>-Route: {result: [...rows...]}

            Route-->>UI: SSE: {"type":"tool_result","rows":N}
            Route->>Provider: Continua com tool_result no histórico
        else LLM retorna texto
            Provider-->>LLM: event: text_delta / content_block_delta
            LLM-->>Route: TextEvent (chunk)
            Route-->>UI: SSE: {"type":"text","text":"chunk..."}
            Note over UI: Renderiza texto progressivamente
        end
    end

    Provider-->>-LLM: stopReason: end_turn
    LLM-->>Route: DoneEvent
    Route-->>-UI: SSE: {"type":"done"}\nConnection close

    UI->>UI: Renderiza:\n- Texto formatado com markdown\n- Tabelas HTML estilizadas\n- Gráficos automáticos (Area/Bar/Line)\n- Follow-up suggestions
```

## Seleção do Provider LLM

```mermaid
flowchart TD
    Start([Nova requisição /api/converse]) --> ReadEnv[Lê LLM_PROVIDER do ambiente]

    ReadEnv --> P1{LLM_PROVIDER}

    P1 -->|bedrock| B1[BedrockProvider\nEndpoint: bedrock-runtime.{region}.amazonaws.com\nAuth: Bearer AWS_BEARER_TOKEN_BEDROCK\nFormato: Bedrock Converse API]

    P1 -->|anthropic| B2[AnthropicProvider\nEndpoint: api.anthropic.com/v1/messages\nAuth: x-api-key: LLM_API_KEY\nFormato: Anthropic Messages API]

    P1 -->|openai| B3[OpenAIProvider\nEndpoint: api.openai.com/v1/chat/completions\nAuth: Bearer LLM_API_KEY\nFormato: OpenAI Chat Completions]

    P1 -->|ollama| B4[OllamaProvider\nEndpoint: LLM_BASE_URL/api/chat\nAuth: nenhuma\nFormato: Ollama JSON\nUso: modelo local llama3/qwen2.5/...]

    P1 -->|openai-compatible| B5[OpenAI-Compatible\nEndpoint: LLM_BASE_URL/v1/chat/completions\nAuth: Bearer LLM_API_KEY opcional\nUso: LM Studio, vLLM, Azure, Mistral...]

    B1 & B2 & B3 & B4 & B5 --> Norm[Normaliza para\nformato interno\nunificado]

    Norm --> Stream[Streaming SSE\npara o cliente]
```

## Configuração Rápida por Provider

```mermaid
flowchart LR
    subgraph ENV["Variáveis de Ambiente"]
        E1["LLM_PROVIDER=bedrock\nLLM_MODEL=us.anthropic.claude-sonnet-4-6\nAWS_REGION=us-east-1\nAWS_BEARER_TOKEN_BEDROCK=ABSKQmV..."]
        E2["LLM_PROVIDER=anthropic\nLLM_MODEL=claude-opus-4-6\nLLM_API_KEY=sk-ant-..."]
        E3["LLM_PROVIDER=openai\nLLM_MODEL=gpt-4o\nLLM_API_KEY=sk-..."]
        E4["LLM_PROVIDER=ollama\nLLM_MODEL=llama3.1:8b\nLLM_BASE_URL=http://ollama:11434"]
        E5["LLM_PROVIDER=openai-compatible\nLLM_MODEL=local-model\nLLM_BASE_URL=http://lmstudio:1234\nLLM_API_KEY=lm-studio (opcional)"]
    end
    E1 -->|"☁️ AWS (padrão)"| USE1[Produção Gov]
    E2 -->|"🤖 Anthropic API"| USE2[Produção alternativa]
    E3 -->|"🟢 OpenAI"| USE3[Produção alternativa]
    E4 -->|"🏠 Local/Privado"| USE4[Ambientes sem internet]
    E5 -->|"🔧 Custom API"| USE5[LM Studio · vLLM · Azure]
```

## Renderização da Resposta

```mermaid
flowchart TD
    SSE[SSE: texto acumulado] --> Parse[Parser de resposta]

    Parse --> T1{Contém tabela\nmarkdown?}
    T1 -->|Sim| Render1[renderMarkdownTable()\nconverte em HTML estilizado]

    Parse --> T2{Contém\n---Explore mais:}
    T2 -->|Sim| Render2[Extrai follow-up suggestions\nexibe como chips clicáveis]

    Parse --> T3{Dados numéricos\nem série temporal?}
    T3 -->|Sim| Render3{Tipo de gráfico}
    Render3 -->|1 série| Chart1[AreaChart Recharts]
    Render3 -->|N séries| Chart2[LineChart Recharts]
    Render3 -->|Comparativo| Chart3[BarChart Recharts]

    Parse --> T4{Dados por UF?}
    T4 -->|Sim| Render4[BrasilMap choropleth\nclicável por estado]

    Render1 & Render2 & Chart1 & Chart2 & Chart3 & Render4 --> Display[Exibe na UI]
```
