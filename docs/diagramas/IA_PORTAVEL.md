# IA Portável — Suporte Multi-Provider LLM

## Arquitetura da Abstração

```mermaid
flowchart TD
    Route["POST /api/converse\nroute.ts"] --> LLM["llm.ts\ncallLLM(messages, tools, system)"]

    LLM --> Config["getLLMConfig()\nlê LLM_PROVIDER do .env"]

    Config --> P1{LLM_PROVIDER}

    P1 -->|bedrock| B1["callBedrock()\nPOST bedrock-runtime.{region}.amazonaws.com\n/model/{model}/converse\nAuth: Bearer AWS_BEARER_TOKEN_BEDROCK\nFormato: Bedrock Converse API"]

    P1 -->|anthropic| B2["callAnthropic()\nPOST api.anthropic.com/v1/messages\nAuth: x-api-key: LLM_API_KEY\nFormato: Anthropic Messages API\nStreaming: SSE delta events"]

    P1 -->|openai| B3["callOpenAI()\nPOST api.openai.com/v1/chat/completions\nAuth: Bearer LLM_API_KEY\nFormato: OpenAI Chat Completions\ntool_choice: auto"]

    P1 -->|ollama| B4["callOpenAI()\nPOST LLM_BASE_URL/v1/chat/completions\nAuth: nenhuma\nFormato: OpenAI-compatible\nExemplo: http://ollama:11434"]

    P1 -->|openai-compatible| B5["callOpenAI()\nPOST LLM_BASE_URL/v1/chat/completions\nAuth: Bearer LLM_API_KEY (opcional)\nUso: LM Studio · vLLM · Azure · Mistral\nGroq · Together · Anyscale · LocalAI"]

    B1 & B2 & B3 & B4 & B5 --> Norm["Normaliza para\nContentBlock[] + stopReason\n(formato Anthropic interno)"]

    Norm --> Route2["Route.ts:\nProcessa tool_use → chama MCP\nFaz streaming SSE para o browser"]
```

## Configuração por Provider

### 1. AWS Bedrock (padrão — produção Gov)
```env
LLM_PROVIDER=bedrock
LLM_MODEL=us.anthropic.claude-sonnet-4-6
AWS_REGION=us-east-1
AWS_BEARER_TOKEN_BEDROCK=ABSKQmVkcm9jay...
```

### 2. Anthropic API direta
```env
LLM_PROVIDER=anthropic
LLM_MODEL=claude-opus-4-6
LLM_API_KEY=sk-ant-api03-...
```

### 3. OpenAI
```env
LLM_PROVIDER=openai
LLM_MODEL=gpt-4o
LLM_API_KEY=sk-proj-...
```

### 4. Ollama (local, sem internet)
```env
LLM_PROVIDER=ollama
LLM_MODEL=llama3.1:8b
LLM_BASE_URL=http://localhost:11434
# Sem LLM_API_KEY
```

**Modelos locais recomendados para Ollama:**

| Modelo | Tamanho | Capacidade |
|--------|---------|-----------|
| `llama3.1:8b` | 5 GB | Boa para consultas simples |
| `llama3.1:70b` | 40 GB | Próxima de GPT-4 para SQL |
| `qwen2.5-coder:14b` | 9 GB | Excelente para geração SQL |
| `mistral-nemo:12b` | 7 GB | Bom equilíbrio performance/custo |
| `deepseek-coder-v2:16b` | 9 GB | SQL + análise de dados |

### 5. LM Studio (local GUI)
```env
LLM_PROVIDER=openai-compatible
LLM_MODEL=nome-do-modelo-carregado
LLM_BASE_URL=http://localhost:1234
```

### 6. Azure OpenAI
```env
LLM_PROVIDER=openai-compatible
LLM_MODEL=gpt-4o
LLM_BASE_URL=https://SEU-RECURSO.openai.azure.com/openai/deployments/gpt-4o
LLM_API_KEY=SUA_AZURE_API_KEY
```

### 7. Groq (inferência rápida)
```env
LLM_PROVIDER=openai-compatible
LLM_MODEL=llama-3.1-70b-versatile
LLM_BASE_URL=https://api.groq.com/openai
LLM_API_KEY=gsk_...
```

### 8. Mistral AI
```env
LLM_PROVIDER=openai-compatible
LLM_MODEL=mistral-large-latest
LLM_BASE_URL=https://api.mistral.ai
LLM_API_KEY=...
```

## Deploy com Ollama no Docker Compose

```yaml
# Adicione ao docker-compose.yml para modo local sem internet
services:
  ollama:
    image: ollama/ollama:latest
    container_name: pi_ollama
    restart: unless-stopped
    volumes:
      - ollama_data:/root/.ollama
    # Para GPU NVIDIA:
    # deploy:
    #   resources:
    #     reservations:
    #       devices:
    #         - driver: nvidia
    #           count: 1
    #           capabilities: [gpu]
    networks:
      - pi_network

  # Baixar modelo na inicialização
  ollama-init:
    image: ollama/ollama:latest
    depends_on: [ollama]
    entrypoint: >
      sh -c "sleep 5 && ollama pull llama3.1:8b"
    environment:
      OLLAMA_HOST: http://ollama:11434
    networks:
      - pi_network

volumes:
  ollama_data:
    name: pi_ollama_data
```

```env
# .env para modo local
LLM_PROVIDER=ollama
LLM_MODEL=llama3.1:8b
LLM_BASE_URL=http://ollama:11434
```

## Verificação do Provider Ativo

```bash
# GET /api/converse retorna o provider configurado
curl http://localhost:3000/api/converse
# Resposta: {"llm":{"provider":"bedrock","model":"us.anthropic.claude-sonnet-4-6",...},"mcp":"http://pi_mcp_postgres:3001"}
```

## Comparativo de Providers

```mermaid
quadrantChart
    title Providers LLM — Custo vs Qualidade para Análise de Dados
    x-axis Baixo Custo --> Alto Custo
    y-axis Baixa Qualidade --> Alta Qualidade
    quadrant-1 Ideal para produção
    quadrant-2 Alta qualidade, caro
    quadrant-3 Econômico, limitado
    quadrant-4 Caro, não justifica
    Ollama llama3.1 8b: [0.05, 0.55]
    Ollama qwen2.5-coder: [0.05, 0.70]
    Groq llama3.1 70b: [0.20, 0.80]
    Mistral Large: [0.45, 0.78]
    GPT-4o mini: [0.30, 0.72]
    GPT-4o: [0.65, 0.88]
    Claude Sonnet 4.6: [0.60, 0.92]
    Bedrock Claude: [0.55, 0.93]
    Claude Opus 4.6: [0.90, 0.97]
```
