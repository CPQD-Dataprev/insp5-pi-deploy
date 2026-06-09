# Esquema do Banco de Dados — Diagramas ER

## Schema `geo` — Dimensões Geográficas

```mermaid
erDiagram
    REGIAO {
        smallint id PK
        char_2 sigla UK
        varchar_20 nome
    }
    UF {
        smallint cod_uf PK
        char_2 sigla UK
        varchar_50 nome
        smallint regiao_id FK
    }
    MUNICIPIO {
        char_7 cod_ibge PK
        char_6 cod_ibge_6 UK
        varchar_100 nome
        varchar_100 nome_norm "GENERATED (unaccent)"
        char_2 uf_sigla FK
        smallint cod_uf FK
        smallint regiao_id FK
        boolean capital
        integer populacao_2022
        integer populacao_0a6_2022
        numeric_9_6 lat
        numeric_9_6 lon
        timestamptz created_at
    }

    REGIAO ||--o{ UF : "tem"
    UF ||--o{ MUNICIPIO : "contém"
    REGIAO ||--o{ MUNICIPIO : "agrupa"
```

## Schema `saude` — Saúde Materno-Infantil

```mermaid
erDiagram
    NASCIDO_VIVO {
        bigserial id PK
        smallint ano
        smallint fonte_id FK
        char_6 cod_municipio_nasc FK
        char_6 cod_municipio_res FK
        smallint idade_mae
        smallint escolaridade_mae FK
        smallint raca_cor_mae FK
        smallint consultas_prenatal
        smallint semanas_gestacao
        smallint tipo_parto FK
        char_1 sexo
        smallint peso_gramas
        boolean baixo_peso "GENERATED peso < 2500"
        boolean muito_baixo_peso "GENERATED peso < 1500"
        boolean anomalia_congenita
        varchar_5 cod_anomalia FK
        timestamptz created_at
    }
    OBITO_INFANTIL {
        bigserial id PK
        smallint ano
        smallint fonte_id FK
        char_6 cod_municipio_res FK
        char_6 cod_municipio_ocor FK
        smallint idade_dias
        smallint idade_anos
        varchar_20 faixa_etaria "GENERATED"
        char_1 sexo
        smallint raca_cor FK
        varchar_5 causa_basica FK
        char_2 causa_capitulo
        timestamptz created_at
    }
    INTERNACAO_INFANTIL {
        bigserial id PK
        smallint ano
        smallint mes
        smallint fonte_id FK
        char_6 cod_municipio_res FK
        smallint idade_anos
        char_1 sexo
        smallint raca_cor FK
        varchar_5 diag_principal FK
        smallint dias_permanencia
        boolean obito
        numeric_10_2 valor_total
        timestamptz created_at
    }
    COBERTURA_VACINAL {
        char_6 cod_municipio PK_FK
        smallint ano PK
        varchar_5 cod_vacina PK_FK
        smallint fonte_id FK
        integer doses_aplicadas
        integer populacao_alvo
        numeric_6_2 cobertura_pct
        numeric_5_2 meta_pct
        boolean atingiu_meta "GENERATED"
    }

    MUNICIPIO ||--o{ NASCIDO_VIVO : "residência"
    MUNICIPIO ||--o{ OBITO_INFANTIL : "residência"
    MUNICIPIO ||--o{ INTERNACAO_INFANTIL : "residência"
    MUNICIPIO ||--o{ COBERTURA_VACINAL : "aplica"
```

## Schema `educacao` — Educação Infantil

```mermaid
erDiagram
    ESCOLA {
        char_8 co_entidade PK
        varchar_100 no_entidade
        char_6 cod_municipio FK
        smallint tp_dependencia
        smallint tp_localizacao
        boolean in_creche
        boolean in_pre_escola
        smallint ano_censo
        boolean ativo
    }
    CENSO_ESCOLAR_MUNICIPIO_ANO {
        char_6 cod_municipio PK_FK
        smallint ano PK
        integer total_escolas_creche
        integer total_escolas_preescola
        integer total_matriculas_creche
        integer total_matriculas_preescola
        integer matriculas_creche_pub
        integer matriculas_creche_priv
        integer matriculas_preescola_pub
        integer matriculas_preescola_priv
        smallint fonte_id FK
    }
    FREQUENCIA_CRECHE {
        char_6 cod_municipio FK
        char_2 uf_sigla FK
        varchar_10 nivel
        smallint ano
        varchar_10 faixa_etaria
        smallint raca_cor FK
        boolean frequenta
        integer total
        numeric_5_2 proporcao_pct
    }

    MUNICIPIO ||--o{ ESCOLA : "localiza"
    MUNICIPIO ||--|| CENSO_ESCOLAR_MUNICIPIO_ANO : "agrega"
    MUNICIPIO ||--o{ FREQUENCIA_CRECHE : "por município"
```

## Schema `violencia` — Violência contra Crianças

```mermaid
erDiagram
    NOTIFICACAO_VIVA {
        bigserial id PK
        smallint ano
        smallint fonte_id FK
        char_6 cod_municipio_notif FK
        char_6 cod_municipio_res FK
        smallint idade_anos "CHECK 0-6"
        char_1 sexo
        smallint raca_cor FK
        smallint tipo_violencia_id FK
        boolean violencia_fisica
        boolean violencia_sexual
        boolean violencia_psicolog
        boolean negligencia
        boolean trabalho_infantil
        smallint relacao_agressor
        char_1 agressor_sexo
        timestamptz created_at
    }
    DISQUE100 {
        bigserial id PK
        smallint ano
        smallint semestre
        smallint fonte_id FK
        char_2 uf_sigla FK
        char_6 cod_municipio FK
        varchar_20 faixa_etaria_vitima
        char_1 sexo_vitima
        varchar_60 tipo_violacao
        varchar_80 subtipo_violacao
        varchar_60 vinculo_violador
        timestamptz created_at
    }
    DISQUE100_UF_ANO {
        char_2 uf_sigla PK_FK
        smallint ano PK
        integer total_denuncias
        integer vitimas_0a6
        integer vitimas_0a17
    }

    MUNICIPIO ||--o{ NOTIFICACAO_VIVA : "notifica"
    MUNICIPIO ||--o{ DISQUE100 : "denuncia"
    UF ||--o{ DISQUE100_UF_ANO : "agrega"
```

## Schema `protecao_social` — Proteção Social

```mermaid
erDiagram
    BENEFICIOS_MUNICIPIO_ANO {
        char_6 cod_municipio PK_FK
        smallint ano PK
        smallint fonte_id FK
        integer nbf_familias
        numeric_12_2 nbf_valor_total
        integer bpc_beneficiarios
        numeric_12_2 bpc_valor_total
    }
    SUAS_MUNICIPIO_ANO {
        char_6 cod_municipio PK_FK
        smallint ano PK
        smallint fonte_id FK
        smallint qtd_cras
        boolean cras_tem_sala_crianca
        boolean tem_conselho_tutelar
        boolean tem_cmdca
        boolean tem_plano_primeira_infancia
        smallint qtd_abrigos_crianca
    }
    CRAS_ATENDIMENTO {
        char_6 cod_municipio PK_FK
        smallint ano PK
        smallint mes PK
        integer total_familias_referencia
        integer familias_com_crianca_0a6
        integer visitas_domiciliares
    }

    MUNICIPIO ||--|| BENEFICIOS_MUNICIPIO_ANO : "recebe"
    MUNICIPIO ||--|| SUAS_MUNICIPIO_ANO : "estrutura"
    MUNICIPIO ||--o{ CRAS_ATENDIMENTO : "atende"
```

## Schema `indicadores` — Views Materializadas

```mermaid
erDiagram
    POP_FAIXA_ETARIA {
        char_6 cod_municipio PK_FK
        char_2 uf_sigla
        bigint pop_0a5
        bigint pop_0a3
        bigint pop_4a5
        bigint pop_0a6
    }
    POP_FAIXA_ETARIA_UF {
        char_2 uf_sigla PK
        bigint pop_0a5
        bigint pop_0a3
        bigint pop_4a5
        bigint pop_0a6
    }
    POP_FAIXA_ETARIA_BR {
        bigint pop_0a5
        bigint pop_0a3
        bigint pop_4a5
        bigint pop_0a6
    }

    MUNICIPIO ||--|| POP_FAIXA_ETARIA : "Censo 2022"
    UF ||--|| POP_FAIXA_ETARIA_UF : "agrega"
```

## Relacionamentos Globais entre Schemas

```mermaid
flowchart TD
    subgraph GEO["geo (dimensão)"]
        M[municipio\ncod_ibge_6]
        U[uf\nsigla]
        R[regiao\nid]
    end
    subgraph DIM["dim (dimensão)"]
        D1[raca_cor]
        D2[vacina]
        D3[cid10]
        D4[fonte_dado]
    end
    subgraph SAUDE["saude"]
        S1[nascido_vivo]
        S2[obito_infantil]
        S3[internacao_infantil]
        S4[cobertura_vacinal]
    end
    subgraph EDUC["educacao"]
        E1[censo_escolar_municipio_ano]
    end
    subgraph VIO["violencia"]
        V1[notificacao_viva]
        V2[disque100]
    end
    subgraph PROT["protecao_social"]
        P1[beneficios_municipio_ano]
    end
    subgraph IND["indicadores (views mat.)"]
        I1[pop_faixa_etaria]
    end

    M -->|FK cod_ibge_6| S1 & S2 & S3 & S4 & E1 & V1 & V2 & P1 & I1
    U -->|FK uf_sigla| M & V2
    D1 -->|FK raca_cor| S1 & S2 & S3 & V1
    D2 -->|FK cod_vacina| S4
    D3 -->|FK cid10| S2 & S3
    D4 -->|FK fonte_id| S1 & S2 & S3 & S4 & E1 & V1 & V2 & P1

    style GEO fill:#e3f2fd
    style DIM fill:#f3e5f5
    style SAUDE fill:#e8f5e9
    style EDUC fill:#fff8e1
    style VIO fill:#ffebee
    style PROT fill:#e0f7fa
    style IND fill:#f1f8e9
```
