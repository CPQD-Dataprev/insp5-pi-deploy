# Fluxo do Pipeline ETL

## Visão Geral do Pipeline

```mermaid
flowchart TD
    subgraph FONTES["📥 Fontes Públicas"]
        S1[DATASUS\nSINASC · SIM · SIH\nPNI · SINAN]
        S2[INEP/MEC\nCenso Escolar]
        S3[IBGE\nCenso 2022]
        S4[MDHC\nDisque 100]
        S5[Portal Transparência\nNBF · BPC]
    end

    subgraph ETL["⚙️ ETL Python 3.12"]
        E1[load_sinasc.py\nPySUS → DBC → CSV → PG\nAnual · 23M registros]
        E2[load_sim.py\nÓbitos infantis\nAnual · 245k registros]
        E3[load_sih.py\nInternações 0-6 anos\nAnual · 5M registros]
        E4[load_pni.py\nCobertura vacinal\n1994-2022 confiável]
        E5[load_sinan_viol.py\nViolência 0-9 anos\nAnual · 1.9M registros]
        E6[load_censo_escolar.py\nMatrículas creche/pré-escola\nAnual · 110k agregados]
        E7[load_disque100_municipio.py\nDenúncias Ouvidoria\nSemestral · 4.4M]
        E8[load_nbf_historico.py\nBolsa Família\nMensal · 89k agregados]
        E9[load_bpc_historico.py\nBenefício Prestação Cont.\nMensal · 89k agregados]
    end

    subgraph VALIDA["✅ Validação"]
        V1{Idempotência\nON CONFLICT DO UPDATE}
        V2{Gaps detectados\nautomaticamente}
        V3{Retry com backoff\nexponencial}
    end

    subgraph DB["🗄️ PostgreSQL 17"]
        D1[(saude.*\nSINASC/SIM/SIH/PNI/SINAN)]
        D2[(educacao.*\nCenso Escolar)]
        D3[(violencia.*\nSINAN/Disque100)]
        D4[(protecao_social.*\nNBF/BPC)]
        D5[(geo.*\nMunicípios/UFs/Regiões)]
        D6[(indicadores.*\nViews Materializadas)]
    end

    subgraph REFRESH["🔄 Pós-carga"]
        R1[REFRESH MATERIALIZED VIEW\npop_faixa_etaria]
        R2[ANALYZE tables\nAtualiza estatísticas PG]
        R3[VACUUM ANALYZE\nLimpeza e performance]
    end

    S1 -->|PySUS/FTP| E1 & E2 & E3 & E4
    S2 -->|HTTP/ZIP| E6
    S3 -->|SIDRA API| D5
    S4 -->|HTTP/Excel| E7
    S5 -->|HTTP/CSV| E8 & E9
    S1 -->|SINAN VIVA/DBC| E5

    E1 --> V1 --> D1
    E2 --> V1 --> D1
    E3 --> V2 --> V3 --> D1
    E4 --> V1 --> D1
    E5 --> V2 --> D3
    E6 --> V1 --> D2
    E7 --> V2 --> D3
    E8 --> V1 --> D4
    E9 --> V1 --> D4

    D1 & D2 & D3 & D4 --> R1 --> D6
    D6 --> R2 --> R3
```

## Fluxo Detalhado: SINASC (Exemplo)

```mermaid
sequenceDiagram
    participant Script as load_sinasc.py
    participant PySUS as PySUS/DATASUS FTP
    participant Parser as Pandas DBC Parser
    participant PG as PostgreSQL
    participant Log as logs/sinasc.log

    Script->>Log: Início · detecta anos faltantes
    Script->>PG: SELECT DISTINCT ano FROM saude.nascido_vivo
    PG-->>Script: [2022, 2023, 2024] (anos existentes)
    Note over Script: Gap detectado: 2015-2021 faltando

    loop Para cada UF × Ano faltante
        Script->>PySUS: fetch_file(SINASC, UF, ANO)
        PySUS-->>Script: arquivo .DBC (binário DATASUS)
        Script->>Parser: read_dbc_file()
        Parser-->>Script: DataFrame com ~100k linhas
        Script->>Script: Normaliza campos\nFiltros FK válidas\ntipo_parto inválido → NULL
        Script->>PG: INSERT ... ON CONFLICT DO UPDATE
        PG-->>Script: rows inserted/updated
        Script->>Log: Checkpoint progresso JSON
    end

    Script->>PG: REFRESH MATERIALIZED VIEW indicadores.pop_faixa_etaria
    Script->>Log: Relatório final: gaps=0
```

## Controle de Idempotência

```mermaid
flowchart LR
    A[Script ETL] -->|INSERT INTO tabela| B{Conflito PK?}
    B -->|Não| C[INSERT normal]
    B -->|Sim| D[ON CONFLICT DO UPDATE\nSET campos = EXCLUDED.campos]
    C & D --> E[Commit]
    E --> F[Log: rows=N upserted]

    style D fill:#e8f5e9,stroke:#4caf50
```

## Frequência de Atualização

| Script | Frequência | Trigger |
|--------|-----------|---------|
| `load_sinasc.py` | Anual (jan/fev) | DATASUS publica dados do ano anterior |
| `load_sim.py` | Anual | DATASUS |
| `load_sih.py` | Anual | DATASUS |
| `load_pni.py` | Anual (ref: 2018) | RNDS 2023-2024 incompleto |
| `load_censo_escolar.py` | Anual (nov/dez) | INEP publica dados do ano corrente |
| `load_sinan_viol.py` | Anual | DATASUS |
| `load_disque100_municipio.py` | Semestral | MDHC |
| `load_nbf_historico.py` | Mensal | Portal Transparência |
| `load_bpc_historico.py` | Mensal | Portal Transparência |
