# Endpoints da API REST — Referência Completa

## Mapa de Rotas

```mermaid
flowchart LR
    subgraph GET_ENDPOINTS["GET Endpoints"]
        G1["/api/health\nDB + Redis status"]
        G2["/api/readiness\nK8s probe"]
        G3["/api/indicadores\n?tipo=nacional|uf|municipio\n&cod=XXXXXX"]
        G4["/api/nacional\n?tipo=saude|educacao|\nviolencia|dignidade|\nviolencia_municipio\n&cod=XXXXXX"]
        G5["/api/estados\n?tipo=saude|educacao|\ndireitos|dignidade\n&uf=XX"]
        G6["/api/municipios\n?busca=nome\n?cod=XXXXXX"]
        G7["/api/municipios-geo\n?uf=XX\nGeoJSON + nomes"]
        G8["/api/mapa-uf\n?tipo=violencia|saude|\neducacao|dignidade"]
        G9["/api/desagregacao\n?tipo=saude|violencia|\neducacao\n&uf=XX&cod=XXXXXX"]
        G10["/api/download\n?tipo=X&uf=XX&fmt=csv|xlsx"]
    end

    subgraph POST_ENDPOINTS["POST Endpoints"]
        P1["/api/converse\nBody: {message, history,\ncod_municipio?}\nResponse: SSE stream"]
    end
```

## Contratos de Entrada/Saída

```mermaid
classDiagram
    class IndicadoresResponse {
        +string tipo
        +number ano_ref
        +number creche_cobertura_pct
        +number preescola_cobertura_pct
        +number vacinal_cobertura_pct
        +number sinan_taxa_100k
        +number disque100_taxa_100k
        +number nbf_familias
        +number bpc_beneficiarios
        +number prematuridade_taxa_mil
        +number baixo_peso_taxa_mil
        +number prenatal_adequado_pct
        +number internacoes_taxa_mil
    }

    class NacionalResponse {
        +string tipo
        +KPI[] kpis
        +SerieTemporal[] serie
        +MapaUF[] mapa
        +DesagregacaoRaca[] desagregacao
    }

    class EstadoResponse {
        +string uf
        +string nome_uf
        +KPI[] kpis_uf
        +number referencia_brasil
        +SerieTemporal[] serie_uf
        +SerieTemporal[] serie_br
        +MunicipioRanking[] top_municipios
        +MapaMunicipio[] mapa_municipios
    }

    class MunicipioResponse {
        +string cod_ibge_6
        +string nome
        +string uf_sigla
        +number populacao_2022
        +number populacao_0a6_2022
        +KPI[] kpis
        +number referencia_uf
        +number referencia_brasil
    }

    class ConverseRequest {
        +string message
        +Message[] history
        +string cod_municipio
    }

    class ConverseSSEEvent {
        +string type "text|tool_call|tool_result|error|done"
        +string text
        +string toolName
        +object toolInput
        +string toolResult
        +number queryCount
    }

    NacionalResponse --> KPI
    EstadoResponse --> KPI
    MunicipioResponse --> KPI

    class KPI {
        +string indicador
        +number valor
        +string unidade
        +number ano
        +string fonte
    }
```

## Parâmetros por Endpoint

```mermaid
flowchart TD
    subgraph PARAMS_NACIONAL["/api/nacional — Parâmetros"]
        PN1["tipo=saude\n→ prematuridade · baixo_peso · prenatal\n   internacoes · vacinacao"]
        PN2["tipo=educacao\n→ matriculas_creche · matriculas_preescola\n   cobertura_creche_pct · cobertura_preescola_pct"]
        PN3["tipo=violencia\n→ notificacoes_sinan · denuncias_disque100"]
        PN4["tipo=dignidade\n→ nbf_familias · bpc_beneficiarios"]
        PN5["tipo=violencia_municipio&cod=XXXXXX\n→ dados do município específico"]
    end

    subgraph PARAMS_ESTADOS["/api/estados — Parâmetros"]
        PE1["tipo=saude&uf=SP\n→ dados saúde do estado SP"]
        PE2["tipo=educacao&uf=MG\n→ dados educação do estado MG"]
        PE3["tipo=direitos&uf=RJ\n→ violência + disque100"]
        PE4["tipo=dignidade&uf=BA\n→ NBF + BPC do estado"]
    end

    subgraph PARAMS_DOWNLOAD["/api/download — Parâmetros"]
        PD1["tipo=saude|educacao|violencia|dignidade"]
        PD2["uf=XX (opcional, filtra por UF)"]
        PD3["cod=XXXXXX (opcional, filtra por município)"]
        PD4["fmt=csv (padrão) | xlsx"]
        PD5["ano=2023 (opcional, filtra por ano)"]
    end
```

## Fluxo de Autenticação (Futuro)

```mermaid
sequenceDiagram
    participant Client
    participant API
    participant Auth as Auth Middleware (futuro)

    Note over API: Atualmente: API pública sem autenticação
    Note over Auth: Planejado: JWT ou API Key para endpoints de download

    Client->>API: GET /api/indicadores
    API-->>Client: 200 OK (público)

    Client->>API: GET /api/download?tipo=saude&fmt=xlsx
    API->>Auth: Verifica token (futuro)
    Auth-->>API: OK / 401 Unauthorized
    API-->>Client: 200 OK + arquivo / 401
```

## Exemplos de Chamadas

```bash
# KPIs nacionais
curl "http://localhost:3000/api/indicadores?tipo=nacional"

# Dados de saúde de SP
curl "http://localhost:3000/api/estados?tipo=saude&uf=SP"

# Violência no município de Aracaju (SE)
curl "http://localhost:3000/api/nacional?tipo=violencia_municipio&cod=280030"

# GeoJSON dos municípios do Ceará
curl "http://localhost:3000/api/municipios-geo?uf=CE"

# Desagregação por raça/cor — educação no RS
curl "http://localhost:3000/api/desagregacao?tipo=educacao&uf=RS"

# Export CSV — dignidade nacional
curl "http://localhost:3000/api/download?tipo=dignidade&fmt=csv" -o dignidade.csv

# Chat IA (SSE)
curl -N -X POST "http://localhost:3000/api/converse" \
  -H "Content-Type: application/json" \
  -d '{"message":"Qual estado tem maior cobertura vacinal?","history":[]}'
```
