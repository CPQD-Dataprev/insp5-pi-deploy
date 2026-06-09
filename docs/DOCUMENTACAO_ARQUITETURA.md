# Documentação Técnica — Arquitetura e Modelo de Dados
**Observatório de Dados da Primeira Infância**
**Versão:** 2.0 | **Data:** 18 de maio de 2026

---

## 1. Visão Geral da Arquitetura

```mermaid
graph TB
    subgraph INTERNET["Internet / Usuário"]
        USER[👤 Gestor / Pesquisador]
    end

    subgraph GCP["GCP — Instância de Produção (104.196.10.225)"]
        NGINX["nginx\n(porta 80)\nReverse Proxy"]

        subgraph DOCKER["Docker Containers"]
            APP["pi_app\nNext.js 15\n(porta 3000)"]
            PG["pi_postgres\nPostgreSQL 17\n(porta 5432)"]
            REDIS["pi_redis\nRedis 7\n(porta 6379)"]
        end

        subgraph ETL["Pipeline ETL (Python 3)"]
            MON["monitor_apis.sh\n(cron 5 min)"]
            SCRIPTS["Scripts ETL\n*.py"]
        end
    end

    subgraph FONTES["Fontes de Dados Externas"]
        DATASUS["DATASUS FTP\n(DBC/DBF)"]
        DEMAS["DEMAS API\nPNI Vacinação"]
        PORTAL["Portal Transparência API\nBolsa Família / BPC"]
        SINAN["SINAN API\nArboviroses"]
        INEP["INEP/MEC\nIDEB"]
        SISVAN_API["SISVAN API\nNutrição"]
        IBGE["IBGE / PNAD\nDemografia"]
    end

    subgraph REPO["Repositório"]
        GIT["Bitbucket CPqD\nINSP5/insp5-primeira-infancia"]
    end

    USER -->|"HTTP :80"| NGINX
    NGINX -->|"proxy_pass"| APP
    APP <-->|"queries"| PG
    APP <-->|"cache 30min"| REDIS
    MON -->|"monitora e reinicia"| SCRIPTS
    SCRIPTS -->|"upsert"| PG
    SCRIPTS <-->|"download"| DATASUS
    SCRIPTS <-->|"API REST"| DEMAS
    SCRIPTS <-->|"API REST"| PORTAL
    SCRIPTS <-->|"API REST"| SINAN
    SCRIPTS <-->|"XLSX/ZIP"| INEP
    SCRIPTS <-->|"API REST"| SISVAN_API
    SCRIPTS <-->|"XLSX/CSV"| IBGE
```

---

## 2. Fluxo de Dados (ETL → Banco → App)

```mermaid
flowchart LR
    subgraph COLETA["1. Coleta"]
        F1["DATASUS FTP\n.DBC/.DBF"]
        F2["APIs REST\nJSON"]
        F3["Arquivos\nXLSX/CSV/ZIP"]
    end

    subgraph ETL["2. Transformação ETL"]
        T1["Leitura\n(blast_correct / requests\n/ openpyxl)"]
        T2["Limpeza\n(codificação, nulos,\npadronização IBGE)"]
        T3["Agregação\n(por município, ano,\nfase de vida)"]
        T4["Upsert\nON CONFLICT DO UPDATE"]
    end

    subgraph BD["3. Banco de Dados\nPostgreSQL 17"]
        S1["geo.*\nMunicípios / UFs"]
        S2["dim.*\nDimensões"]
        S3["saude.*"]
        S4["educacao.*"]
        S5["nutricao.*"]
        S6["protecao_social.*"]
        S7["violencia.*"]
        S8["demografia.*"]
    end

    subgraph CACHE["4. Cache"]
        R["Redis 7\nTTL 30 min"]
    end

    subgraph APP["5. Aplicação"]
        API["Next.js API Routes\n/api/indicadores\n/api/estados\n/api/mapa-uf"]
        UI["Dashboard\n4 seções temáticas\nMapa interativo"]
    end

    F1 & F2 & F3 --> T1
    T1 --> T2 --> T3 --> T4
    T4 --> S3 & S4 & S5 & S6 & S7 & S8
    S1 & S2 -->|"JOIN"| S3 & S4 & S5 & S6 & S7 & S8
    BD -->|"query"| R
    R -->|"hit"| API
    BD -->|"miss"| API
    API --> UI
```

---

## 3. Fluxo de Requisição do Usuário

```mermaid
sequenceDiagram
    actor U as Usuário
    participant N as nginx (80)
    participant A as Next.js App (3000)
    participant R as Redis
    participant P as PostgreSQL

    U->>N: GET /viver-com-saude?municipio=3304557
    N->>A: proxy_pass
    A->>A: Renderiza página SSR
    A->>R: GET cache:saude:3304557
    alt Cache HIT
        R-->>A: JSON cached
    else Cache MISS
        A->>P: SELECT ... FROM saude.* WHERE cod_municipio='330455'
        P-->>A: ResultSet
        A->>R: SET cache:saude:3304557 EX 1800
    end
    A-->>N: HTML renderizado
    N-->>U: Resposta HTTP 200
```

---

## 4. Modelo Entidade-Relacionamento (MER)

### 4.1 Schema `geo` — Geografia

```mermaid
erDiagram
    regiao {
        smallint id PK
        char2 sigla
        varchar20 nome
    }
    uf {
        smallint cod_uf PK
        char2 sigla
        varchar50 nome
        smallint regiao_id FK
    }
    municipio {
        varchar7 cod_ibge PK
        varchar6 cod_ibge_6
        varchar100 nome
        varchar2 uf_sigla FK
        smallint cod_uf
        smallint regiao_id
        boolean capital
        integer populacao_2022
        integer populacao_0a6_2022
        numeric lat
        numeric lon
    }

    regiao ||--o{ uf : "tem"
    uf ||--o{ municipio : "contém"
```

### 4.2 Schema `dim` — Dimensões

```mermaid
erDiagram
    fonte_dado {
        smallint id PK
        varchar20 sigla
        varchar100 nome
        varchar60 orgao
        text url
        varchar30 periodicidade
    }
    vacina {
        varchar5 codigo PK
        varchar100 nome
        varchar30 nome_abrev
        boolean alvo_0a6
        smallint idade_alvo_meses_min
        smallint idade_alvo_meses_max
    }
    cid10 {
        varchar5 codigo PK
        varchar300 descricao
        char2 capitulo
        varchar10 grupo
        boolean relevante_0a6
    }
    fase_vida {
        smallint codigo PK
        varchar50 descricao
        smallint idade_min_meses
        smallint idade_max_meses
    }
    raca_cor {
        smallint codigo PK
        varchar30 descricao
    }
    tipo_violencia {
        smallint codigo PK
        varchar80 descricao
        varchar30 categoria
    }
```

### 4.3 Schema `saude` — Saúde

```mermaid
erDiagram
    municipio {
        varchar6 cod_ibge_6 PK
    }
    fonte_dado {
        smallint id PK
    }
    vacina {
        varchar5 codigo PK
    }

    cobertura_vacinal {
        char6 cod_municipio PK
        smallint ano PK
        varchar5 cod_vacina PK
        smallint fonte_id FK
        integer doses_aplicadas
        integer populacao_alvo
        numeric cobertura_pct
        numeric meta_pct
        boolean atingiu_meta
    }

    nascido_vivo {
        bigint id PK
        smallint ano
        smallint fonte_id FK
        char6 cod_municipio_nasc
        char6 cod_municipio_res
        smallint idade_mae
        smallint escolaridade_mae
        smallint raca_cor_mae
        smallint consultas_prenatal
        smallint semanas_gestacao
        boolean gestacao_risco
        smallint tipo_parto
        char1 sexo
        smallint peso_gramas
        boolean baixo_peso
        boolean anomalia_congenita
        varchar cod_anomalia
    }

    obito_infantil {
        bigint id PK
        smallint ano
        smallint fonte_id FK
        char6 cod_municipio_res
        char6 cod_municipio_ocor
        smallint idade_dias
        smallint idade_meses
        smallint idade_anos
        varchar faixa_etaria
        char1 sexo
        smallint raca_cor
        varchar causa_basica
        char2 causa_capitulo
    }

    obito_infantil_municipio_ano {
        char6 cod_municipio PK
        smallint ano PK
        smallint fonte_id FK
        integer total_obitos
        integer obitos_neonatal_precoce
        integer obitos_neonatal_tardio
        integer obitos_pos_neonatal
        integer obitos_1a4
        integer obitos_5a6
        integer nascidos_vivos
        numeric taxa_mortalidade_infantil
        numeric taxa_mortalidade_5anos
    }

    internacao_infantil {
        bigint id PK
        smallint ano
        smallint mes
        smallint fonte_id FK
        varchar cnes
        char6 cod_municipio_res
        char6 cod_municipio_inter
        smallint idade_dias
        smallint idade_meses
        smallint idade_anos
        smallint sexo
        smallint raca_cor
        varchar diag_principal
        char2 diag_capitulo
        smallint dias_permanencia
        boolean obito
        numeric valor_total
    }

    arbovirose_municipio_ano {
        char6 cod_municipio PK
        smallint ano PK
        varchar tipo PK
        integer casos
        integer obitos
        integer fonte_id FK
    }

    previne_brasil {
        char6 cod_municipio PK
        smallint ano PK
        smallint quadrimestre PK
        smallint cod_indicador PK
        varchar descricao_indicador
        integer numerador
        integer denominador
        numeric resultado_pct
        numeric meta_pct
        smallint fonte_id FK
    }

    municipio ||--o{ cobertura_vacinal : "possui"
    vacina ||--o{ cobertura_vacinal : "referencia"
    fonte_dado ||--o{ cobertura_vacinal : "origem"
    municipio ||--o{ nascido_vivo : "local"
    fonte_dado ||--o{ nascido_vivo : "origem"
    municipio ||--o{ obito_infantil : "residencia"
    fonte_dado ||--o{ obito_infantil : "origem"
    municipio ||--o{ obito_infantil_municipio_ano : "agrega"
    fonte_dado ||--o{ obito_infantil_municipio_ano : "origem"
    municipio ||--o{ internacao_infantil : "residencia"
    fonte_dado ||--o{ internacao_infantil : "origem"
    municipio ||--o{ arbovirose_municipio_ano : "notifica"
    fonte_dado ||--o{ arbovirose_municipio_ano : "origem"
    municipio ||--o{ previne_brasil : "avalia"
    fonte_dado ||--o{ previne_brasil : "origem"
```

### 4.4 Schema `educacao` — Educação

```mermaid
erDiagram
    municipio {
        varchar6 cod_ibge_6 PK
    }
    fonte_dado {
        smallint id PK
    }

    censo_escolar_municipio_ano {
        char6 cod_municipio PK
        smallint ano PK
        smallint fonte_id FK
        integer total_escolas_creche
        integer total_escolas_preescola
        integer total_matriculas_creche
        integer total_matriculas_preescola
        integer matriculas_creche_pub
        integer matriculas_creche_priv
        integer matriculas_preescola_pub
        integer matriculas_preescola_priv
    }

    ideb_municipio_ano {
        char6 cod_municipio PK
        smallint ano PK
        varchar20 rede PK
        smallint fonte_id FK
        numeric vl_ideb
        numeric vl_aprovacao
        numeric vl_saeb_lp
        numeric vl_saeb_mt
        numeric vl_projecao
    }

    indicador_docente {
        char6 cod_municipio PK
        smallint ano PK
        varchar30 etapa PK
        smallint fonte_id FK
        numeric ind_afd
        numeric ind_dsu
        numeric ind_ird
        numeric ind_atu
    }

    frequencia_creche {
        char6 cod_municipio
        char2 uf_sigla FK
        varchar10 nivel
        smallint ano
        varchar10 faixa_etaria
        smallint raca_cor FK
        boolean frequenta
        integer total
        numeric proporcao_pct
        varchar60 motivo_nao_frequencia
        smallint fonte_id FK
    }

    motivo_sem_creche {
        varchar10 nivel PK
        varchar60 nivel_nome PK
        smallint ano PK
        varchar5 faixa_etaria PK
        varchar200 motivo PK
        numeric criancas_mil
        smallint fonte_id FK
    }

    municipio ||--o{ censo_escolar_municipio_ano : "tem"
    fonte_dado ||--o{ censo_escolar_municipio_ano : "origem"
    municipio ||--o{ ideb_municipio_ano : "avaliado"
    fonte_dado ||--o{ ideb_municipio_ano : "origem"
    municipio ||--o{ indicador_docente : "tem"
    fonte_dado ||--o{ indicador_docente : "origem"
    municipio ||--o{ frequencia_creche : "registra"
    fonte_dado ||--o{ frequencia_creche : "origem"
```

### 4.5 Schema `nutricao` — Nutrição

```mermaid
erDiagram
    municipio {
        varchar6 cod_ibge_6 PK
    }
    fonte_dado {
        smallint id PK
    }
    fase_vida {
        smallint codigo PK
    }
    regiao {
        smallint id PK
    }
    uf {
        char2 sigla PK
    }

    sisvan_municipio_ano {
        char6 cod_municipio PK
        smallint ano PK
        smallint fase_vida_codigo PK
        smallint fonte_id FK
        integer total_avaliados
        numeric pct_wasting
        numeric pct_overweight
        numeric pct_adequado_peso
    }

    enani_crianca {
        bigint id PK
        smallint fonte_id FK
        smallint regiao_id FK
        varchar20 faixa_etaria_meses
        char1 sexo
        boolean aleitamento_exclusivo_ate6m
        boolean aleitamento_continuado
        boolean stunting
        boolean wasting
        boolean overweight
        boolean anemia
        boolean deficiencia_vitamina_a
        boolean consumo_ultraprocessados
    }

    pof_inseguranca_alimentar {
        integer id PK
        smallint fonte_id FK
        char2 uf_sigla FK
        varchar40 faixa_renda
        varchar30 nivel_inseguranca
        numeric proporcao_pct
        boolean tem_crianca_menor18
        smallint ano_referencia
    }

    municipio ||--o{ sisvan_municipio_ano : "monitora"
    fase_vida ||--o{ sisvan_municipio_ano : "classifica"
    fonte_dado ||--o{ sisvan_municipio_ano : "origem"
    regiao ||--o{ enani_crianca : "registra"
    fonte_dado ||--o{ enani_crianca : "origem"
    uf ||--o{ pof_inseguranca_alimentar : "agrega"
    fonte_dado ||--o{ pof_inseguranca_alimentar : "origem"
```

### 4.6 Schema `protecao_social` — Proteção Social

```mermaid
erDiagram
    municipio {
        varchar6 cod_ibge_6 PK
    }
    fonte_dado {
        smallint id PK
    }

    beneficios_municipio_ano {
        char6 cod_municipio PK
        smallint ano PK
        varchar30 programa PK
        integer fonte_id FK
        integer quantidade_media
        numeric valor_total
    }

    cras_atendimento {
        char6 cod_municipio PK
        smallint ano PK
        smallint mes PK
        smallint fonte_id FK
        integer total_familias_referencia
        integer total_atendimentos
        integer familias_com_crianca_0a6
        integer visitas_domiciliares
        integer grupos_realizados
    }

    creas_atendimento {
        char6 cod_municipio PK
        smallint ano PK
        smallint mes PK
        smallint fonte_id FK
        integer total_atendimentos_paefi
        integer criancas_adolescentes_vitima
    }

    suas_municipio_ano {
        char6 cod_municipio PK
        smallint ano PK
        smallint fonte_id FK
        smallint qtd_cras
        boolean cras_tem_sala_crianca
        boolean tem_conselho_tutelar
        smallint qtd_conselheiros_tutelares
        boolean tem_cmdca
        boolean tem_plano_primeira_infancia
        integer qtd_familias_acolhedoras
        smallint qtd_abrigos_crianca
    }

    munic_primeira_infancia {
        char6 cod_municipio PK
        smallint ano_munic
        smallint fonte_id FK
        boolean tem_lei_primeira_infancia
        boolean tem_secretaria_crianca
        boolean tem_coordenacao_infancia
        boolean tem_comite_intersetorial
        boolean tem_programa_visita_domiciliar
        boolean tem_programa_estimulacao_precoce
        boolean tem_programa_nutricao_infantil
        boolean destina_orcamento_infancia
        boolean servico_registro_nascimento_maternidade
    }

    municipio ||--o{ beneficios_municipio_ano : "recebe"
    fonte_dado ||--o{ beneficios_municipio_ano : "origem"
    municipio ||--o{ cras_atendimento : "realiza"
    fonte_dado ||--o{ cras_atendimento : "origem"
    municipio ||--o{ creas_atendimento : "realiza"
    fonte_dado ||--o{ creas_atendimento : "origem"
    municipio ||--o{ suas_municipio_ano : "tem"
    fonte_dado ||--o{ suas_municipio_ano : "origem"
    municipio ||--o{ munic_primeira_infancia : "classifica"
    fonte_dado ||--o{ munic_primeira_infancia : "origem"
```

### 4.7 Schema `violencia` — Violência

```mermaid
erDiagram
    municipio {
        varchar6 cod_ibge_6 PK
    }
    fonte_dado {
        smallint id PK
    }
    tipo_violencia {
        smallint codigo PK
    }

    notificacao_viva {
        bigint id PK
        smallint ano
        smallint fonte_id FK
        char6 cod_municipio_notif
        char6 cod_municipio_res
        smallint idade_anos
        char1 sexo
        smallint raca_cor FK
        smallint tipo_violencia_id FK
        boolean violencia_fisica
        boolean violencia_sexual
        boolean violencia_psicolog
        boolean negligencia
        boolean trabalho_infantil
        smallint relacao_agressor
        char1 agressor_sexo
    }

    disque100 {
        bigint id PK
        smallint ano
        smallint semestre
        smallint fonte_id FK
        char2 uf_sigla
        char6 cod_municipio
        varchar faixa_etaria_vitima
        char1 sexo_vitima
        varchar tipo_violacao
        varchar subtipo_violacao
        varchar vinculo_violador
    }

    violencia_municipio_ano {
        char6 cod_municipio PK
        smallint ano PK
        smallint fonte_id FK
        integer total_notif_viva
        integer notif_fisica
        integer notif_sexual
        integer notif_psicologica
        integer notif_negligencia
        integer total_disque100
        integer estupro_vulneravel
    }

    atlas_serie {
        integer id PK
        smallint fonte_id FK
        varchar indicador
        varchar nivel
        char6 cod_municipio
        char2 uf_sigla
        smallint ano
        numeric valor
        numeric valor_por_100k
        integer populacao_referencia
    }

    municipio ||--o{ notificacao_viva : "notifica"
    tipo_violencia ||--o{ notificacao_viva : "classifica"
    fonte_dado ||--o{ notificacao_viva : "origem"
    municipio ||--o{ disque100 : "denuncia"
    fonte_dado ||--o{ disque100 : "origem"
    municipio ||--o{ violencia_municipio_ano : "agrega"
    fonte_dado ||--o{ violencia_municipio_ano : "origem"
    municipio ||--o{ atlas_serie : "referencia"
    fonte_dado ||--o{ atlas_serie : "origem"
```

### 4.8 Schema `demografia` — Demografia

```mermaid
erDiagram
    municipio {
        varchar6 cod_ibge_6 PK
    }
    fonte_dado {
        smallint id PK
    }
    uf {
        char2 sigla PK
    }

    populacao_municipio {
        char6 cod_municipio PK
        smallint ano_censo PK
        smallint idade_anos PK
        char1 sexo PK
        integer total
        smallint fonte_id FK
    }

    registro_civil_municipio_ano {
        char6 cod_municipio PK
        smallint ano PK
        smallint fonte_id FK
        integer nascimentos_total
        integer nascimentos_masculino
        integer nascimentos_feminino
        integer nascimentos_parto_normal
        integer nascimentos_parto_cesareo
        integer nascimentos_mae_menor18
        integer obitos_menores_1ano
        integer obitos_1_4anos
        integer obitos_fetais
        numeric prop_cesareas_pct
    }

    registro_nascimento_municipio {
        char6 cod_municipio PK
        smallint ano PK
        smallint fonte_id FK
        integer total_criancas_ate5
        integer com_registro_nascimento
        integer sem_registro_nascimento
        numeric pct_com_registro
    }

    arranjo_domiciliar_uf_ano {
        char2 uf_sigla PK
        smallint ano PK
        smallint fonte_id FK
        varchar40 tipo_arranjo PK
        boolean tem_crianca_0a6
        integer total_domicilios
        numeric proporcao_pct
    }

    municipio ||--o{ populacao_municipio : "tem"
    fonte_dado ||--o{ populacao_municipio : "origem"
    municipio ||--o{ registro_civil_municipio_ano : "registra"
    fonte_dado ||--o{ registro_civil_municipio_ano : "origem"
    municipio ||--o{ registro_nascimento_municipio : "tem"
    fonte_dado ||--o{ registro_nascimento_municipio : "origem"
    uf ||--o{ arranjo_domiciliar_uf_ano : "agrega"
    fonte_dado ||--o{ arranjo_domiciliar_uf_ano : "origem"
```

---

## 5. Relacionamentos entre Schemas

```mermaid
graph LR
    GEO["🗺️ geo\nmunicipio / uf / regiao"]
    DIM["📋 dim\nfonte_dado / vacina\ncid10 / fase_vida\nraca_cor"]

    SAUDE["🏥 saude\nnascido_vivo\nobito_infantil\ncobertura_vacinal\ninternacao_infantil\narbovirose\nprevine_brasil"]

    EDUC["📚 educacao\ncenso_escolar\nideb_municipio_ano\nindicador_docente\nfrequencia_creche"]

    NUTRI["🥗 nutricao\nsissvan_municipio_ano\nenani_crianca\npof_inseguranca"]

    PROT["🤝 protecao_social\nbenefícios\ncras / creas\nsuas / munic_pi"]

    VIOL["🚨 violencia\nnotificacao_viva\ndisque100\natlas_serie"]

    DEMO["👥 demografia\npopulação\nregistro_civil\narranjo_domiciliar"]

    GEO -->|"FK cod_municipio"| SAUDE
    GEO -->|"FK cod_municipio"| EDUC
    GEO -->|"FK cod_municipio"| NUTRI
    GEO -->|"FK cod_municipio"| PROT
    GEO -->|"FK cod_municipio"| VIOL
    GEO -->|"FK cod_municipio"| DEMO

    DIM -->|"FK fonte_id"| SAUDE
    DIM -->|"FK fonte_id"| EDUC
    DIM -->|"FK fonte_id"| NUTRI
    DIM -->|"FK fonte_id"| PROT
    DIM -->|"FK fonte_id"| VIOL
    DIM -->|"FK fonte_id"| DEMO
    DIM -->|"FK cod_vacina"| SAUDE
    DIM -->|"FK fase_vida"| NUTRI
    DIM -->|"FK tipo_violencia"| VIOL
```

---

## 6. Estrutura da Aplicação Next.js

```mermaid
graph TD
    subgraph PAGES["Páginas (SSR)"]
        HOME["/ — Home\nSeletor de município\nMapa do Brasil"]
        SAUDE["/viver-com-saude\nNascimentos, óbitos,\nvacinação, SISVAN,\narboviroses"]
        EDUC["/viver-com-educacao\nCreche, pré-escola,\nIDEB, docentes"]
        DIREITOS["/viver-com-direitos\nViolência, Disque 100,\nRegistro civil"]
        DIGNIDADE["/viver-com-dignidade\nBolsa Família, BPC,\nCRAS, SUAS"]
    end

    subgraph API["API Routes (/api)"]
        IND["/indicadores\n?secao=saude|educacao\n|direitos|dignidade\n&cod=XXXXXX"]
        EST["/estados\n?secao=..."]
        MAPA["/mapa-uf\n?secao=..."]
        HEALTH["/health"]
        MUN["/municipios\n?q=nome"]
    end

    subgraph LIB["Lib"]
        DB["db.ts\nPostgres pool"]
        QUERIES["queries.ts\n~30 funções SQL"]
        CACHE["cache.ts\nRedis wrapper"]
        FORMAT["format.ts\nFormatação BR"]
    end

    subgraph COMP["Componentes"]
        BMAP["BrasilMap\n(SVG interativo)"]
        UFMAP["UfChoroplethMap\n(coroplético por UF)"]
        MMAP["UfMunicipioMap\n(drill-down)"]
        LPICK["LocationPicker\nSeletor município"]
        SECINDC["SecaoIndicador\nLayout padrão"]
    end

    HOME --> BMAP & LPICK
    SAUDE & EDUC & DIREITOS & DIGNIDADE --> SECINDC
    SAUDE --> UFMAP & MMAP
    EDUC --> UFMAP & MMAP
    DIREITOS --> UFMAP & MMAP
    DIGNIDADE --> UFMAP & MMAP

    PAGES -->|"fetch"| API
    API --> CACHE
    CACHE -->|"miss"| QUERIES
    QUERIES --> DB
    DB -->|"pool"| PG[(PostgreSQL)]
```

---

## 7. Pipeline ETL Detalhado

```mermaid
flowchart TD
    START([Início]) --> CHECK{API\ndisponível?}

    CHECK -->|"sim"| FETCH[Buscar dados\nda fonte]
    CHECK -->|"não"| WAIT[Aguardar 5 min\nmonitor_apis.sh]
    WAIT --> CHECK

    FETCH --> PARSE[Parsear\nDBC/JSON/XLSX]
    PARSE --> CLEAN[Limpeza\ncodificação IBGE\nnulos/tipos]
    CLEAN --> AGG[Agregar\npor município/ano]
    AGG --> PROG{Há progresso\nsalvo?}

    PROG -->|"sim"| SKIP[Pular já\nprocessados]
    PROG -->|"não"| UPSERT

    SKIP --> UPSERT[INSERT ... ON CONFLICT\nDO UPDATE]
    UPSERT --> SAVE[Salvar progresso\n/tmp/*.json]
    SAVE --> MORE{Mais\ndados?}

    MORE -->|"sim"| FETCH
    MORE -->|"não"| DONE([Concluído])

    SAVE --> ERR{Erro\nAPI?}
    ERR -->|"503/405"| WAIT
    ERR -->|"não"| MORE
```

---

## 8. Inventário de Tabelas

| Schema | Tabela | Chave Primária | Fonte | Registros (aprox.) |
|--------|--------|---------------|-------|-------------------|
| `geo` | `municipio` | cod_ibge | IBGE | 5.570 |
| `geo` | `uf` | cod_uf | IBGE | 27 |
| `geo` | `regiao` | id | IBGE | 5 |
| `dim` | `fonte_dado` | id | — | ~20 |
| `dim` | `vacina` | codigo | PNI | ~50 |
| `dim` | `cid10` | codigo | DATASUS | ~22.000 |
| `dim` | `fase_vida` | codigo | — | 6 |
| `saude` | `nascido_vivo` | id | SINASC | ~3M/ano |
| `saude` | `obito_infantil` | id | SIM | ~50k/ano |
| `saude` | `obito_infantil_municipio_ano` | municipio+ano | SIM | ~11k |
| `saude` | `internacao_infantil` | id | SIH | ~1,4M/ano |
| `saude` | `cobertura_vacinal` | municipio+ano+vacina | PNI | ~150k |
| `saude` | `arbovirose_municipio_ano` | municipio+ano+tipo | SINAN | ~18k |
| `saude` | `previne_brasil` | municipio+ano+quad+ind | e-Gestor | ~200k |
| `educacao` | `censo_escolar_municipio_ano` | municipio+ano | INEP | ~11k |
| `educacao` | `ideb_municipio_ano` | municipio+ano+rede | INEP | 127.627 |
| `educacao` | `indicador_docente` | municipio+ano+etapa | INEP | ~17k |
| `educacao` | `frequencia_creche` | — | PNAD | ~50k |
| `nutricao` | `sisvan_municipio_ano` | municipio+ano+fase | SISVAN | ~34k |
| `nutricao` | `enani_crianca` | id | ENANI | ~14.558 |
| `nutricao` | `pof_inseguranca_alimentar` | id | POF | ~200 |
| `protecao_social` | `beneficios_municipio_ano` | municipio+ano+programa | Portal Transp. | ~33k |
| `protecao_social` | `cras_atendimento` | municipio+ano+mes | Censo SUAS | ~330k |
| `protecao_social` | `creas_atendimento` | municipio+ano+mes | Censo SUAS | ~330k |
| `protecao_social` | `suas_municipio_ano` | municipio+ano | Censo SUAS | ~28k |
| `protecao_social` | `munic_primeira_infancia` | municipio | MUNIC | ~5.570 |
| `violencia` | `notificacao_viva` | id | SINAN VIVA | ~1,9M |
| `violencia` | `disque100` | id | MDH | ~200k |
| `violencia` | `violencia_municipio_ano` | municipio+ano | SINAN+MDH | ~30k |
| `violencia` | `atlas_serie` | id | Atlas Violência | ~80k |
| `demografia` | `populacao_municipio` | municipio+censo+idade+sexo | IBGE | ~1,1M |
| `demografia` | `registro_civil_municipio_ano` | municipio+ano | IBGE RC | ~17k |
| `demografia` | `registro_nascimento_municipio` | municipio+ano | IBGE | ~17k |
| `demografia` | `arranjo_domiciliar_uf_ano` | uf+ano+tipo | PNAD | ~200 |

---

*Documentação gerada em 18/05/2026. Atualizar a cada sprint.*
