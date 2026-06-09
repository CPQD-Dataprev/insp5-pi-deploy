# Modelagem do Banco de Dados

**Banco:** `primeira_infancia` — PostgreSQL 17
**Schemas:** 8 (geo, dim, saude, nutricao, educacao, violencia, protecao_social, indicadores)
**Migrations:** 19 arquivos SQL versionados (V000–V018)

---

## Visão Geral

O banco segue o modelo **star schema** adaptado para dados governamentais brasileiros. Tabelas dimensionais (`dim.*`, `geo.*`) centralizam codificações compartilhadas; tabelas fato armazenam os microdados por domínio temático; views materializadas (`indicadores.*`) pré-agregam para consumo rápido pela API.

```mermaid
flowchart TB
    subgraph DIM["Dimensões (dim.*)"]
        RC["raca_cor<br/>1=Branca 2=Preta<br/>3=Amarela 4=Parda<br/>5=Indígena 9=Ignorada"]
        VAC["vacina<br/>código · nome<br/>alvo_0a6"]
        CID["cid10<br/>código · capítulo<br/>relevante_0a6"]
        FD["fonte_dado<br/>sigla · órgão · URL"]
        FV["fase_vida<br/>código · idade meses"]
        ESC["escolaridade<br/>código · anos"]
        TP["tipo_parto<br/>código · descrição"]
        TV["tipo_violencia<br/>código · categoria"]
    end

    subgraph GEO["Geografia (geo.*)"]
        REG["regiao<br/>N NE SE S CO"]
        UF["uf<br/>27 estados"]
        MUN["municipio<br/>5.570 registros<br/>cod_ibge · pop_0a6"]
    end

    subgraph FATO["Tabelas Fato"]
        NV["saude.nascido_vivo<br/>~23M registros"]
        OB["saude.obito_infantil<br/>~500K registros"]
        INT["saude.internacao_infantil<br/>~5M registros"]
        COB["saude.cobertura_vacinal"]
        SIS["nutricao.sisvan_crianca<br/>~7M registros"]
        CE["educacao.censo_escolar_*"]
        NOT["violencia.notificacao_viva<br/>~1.9M registros"]
        DQ["violencia.disque100<br/>~3M registros"]
        BEN["protecao_social.beneficios_*"]
    end

    subgraph IND["Views Materializadas (indicadores.*)"]
        I1["nascido_vivo_raca_sexo"]
        I2["obito_raca_sexo"]
        I3["internacao_raca_sexo"]
        I4["sisvan_raca_sexo"]
        I5["violencia_raca_sexo"]
        I6["disque100_raca_municipio"]
        I7["disparidade_raca_municipio"]
    end

    REG --> UF --> MUN
    MUN --> NV & OB & INT & COB & SIS & CE & NOT & DQ & BEN
    RC --> NV & OB & SIS & NOT & DQ
    VAC --> COB
    CID --> OB & INT
    FD --> NV & OB & INT & SIS & CE & NOT & BEN
    NV --> I1
    OB --> I2
    INT --> I3
    SIS --> I4
    NOT --> I5
    DQ --> I6
    I1 & I2 & I3 & I4 & I5 & I6 --> I7
```

---

## Schema `geo` — Geografia

Hierarquia: Região → UF → Município.

```mermaid
erDiagram
    REGIAO {
        smallint id PK "1-5"
        char-2 sigla "N NE SE S CO"
        varchar nome
    }
    UF {
        smallint cod_uf PK "11-53"
        char-2 sigla "AC AL AM..."
        varchar nome
        smallint regiao_id FK
    }
    MUNICIPIO {
        varchar cod_ibge PK "7 dígitos"
        varchar cod_ibge_6 "6 dígitos (DATASUS)"
        varchar nome
        varchar uf_sigla FK
        smallint cod_uf
        smallint regiao_id FK
        boolean capital
        int populacao_2022
        int populacao_0a6_2022
        numeric lat
        numeric lon
    }

    REGIAO ||--o{ UF : "contém"
    UF ||--o{ MUNICIPIO : "contém"
```

**Nota:** O DATASUS usa código IBGE de 6 dígitos (`cod_ibge_6`), enquanto o IBGE oficial usa 7. Ambos são indexados.

---

## Schema `dim` — Dimensões

Tabelas de codificação compartilhadas entre todos os schemas fato.

| Tabela | PK | Registros | Uso |
|--------|-----|-----------|-----|
| `raca_cor` | `codigo` (smallint) | 6 | 1=Branca, 2=Preta, 3=Amarela, 4=Parda, 5=Indígena, 9=Ignorada |
| `vacina` | `codigo` (varchar) | ~30 | Código, nome, idade alvo, flag `alvo_0a6` |
| `cid10` | `codigo` (varchar) | ~12.000 | CID-10 com flag `relevante_0a6` |
| `fonte_dado` | `id` (serial) | ~15 | Sigla, nome, órgão, URL, periodicidade |
| `fase_vida` | `codigo` (smallint) | ~5 | Faixas etárias (neonatal, lactente, pré-escolar) |
| `escolaridade` | `codigo` (smallint) | ~6 | Anos de estudo |
| `tipo_parto` | `codigo` (smallint) | 3 | Vaginal, cesáreo, ignorado |
| `tipo_violencia` | `codigo` (smallint) | ~10 | Física, sexual, psicológica, negligência |

### Codificação Raça/Cor — Atenção

Diferentes sistemas do DATASUS codificam **sexo** de formas distintas:

| Sistema | Masculino | Feminino |
|---------|-----------|----------|
| SINASC / SIM | `'1'` (char) | `'2'` (char) |
| SIH | `1` (smallint) | `3` (smallint) |

As views materializadas normalizam essas diferenças.

---

## Schema `saude` — Saúde Materno-Infantil

### `nascido_vivo` (SINASC)

Microdados de todos os nascimentos no Brasil. ~2,3M registros/ano × 10 anos.

```sql
-- Chave natural: não há (id serial)
-- Índices: (cod_municipio_res, ano, sexo), (raca_cor_mae, ano), (ano)
CREATE TABLE saude.nascido_vivo (
    id                  bigserial PRIMARY KEY,
    ano                 smallint NOT NULL,
    fonte_id            smallint REFERENCES dim.fonte_dado(id),
    cod_municipio_nasc  char(6),
    cod_municipio_res   char(6) NOT NULL,
    idade_mae           smallint,
    escolaridade_mae    smallint REFERENCES dim.escolaridade(codigo),
    raca_cor_mae        smallint REFERENCES dim.raca_cor(codigo),
    consultas_prenatal  smallint,
    semanas_gestacao    smallint,
    tipo_parto          smallint REFERENCES dim.tipo_parto(codigo),
    sexo                char(1),          -- '1'=M, '2'=F
    peso_gramas         smallint,
    baixo_peso          boolean,          -- peso < 2500g
    muito_baixo_peso    boolean,          -- peso < 1500g
    apgar1              smallint,
    apgar5              smallint,
    anomalia_congenita  boolean,
    cod_anomalia        varchar(5) REFERENCES dim.cid10(codigo)
);
```

### `obito_infantil` (SIM)

Óbitos de crianças 0–6 anos. ~50K registros/ano × 10 anos.

```sql
CREATE TABLE saude.obito_infantil (
    id                  bigserial PRIMARY KEY,
    ano                 smallint NOT NULL,
    fonte_id            smallint REFERENCES dim.fonte_dado(id),
    cod_municipio_res   char(6),
    cod_municipio_ocor  char(6),
    idade_dias          smallint,
    idade_meses         smallint,
    idade_anos          smallint,
    faixa_etaria        varchar,          -- 'neonatal_precoce', 'neonatal_tardio', etc.
    sexo                char(1),          -- '1'=M, '2'=F
    raca_cor            smallint REFERENCES dim.raca_cor(codigo),
    causa_basica        varchar(5),       -- CID-10
    causa_capitulo      char(1),
    tipo_obito          smallint          -- 1=fetal, 2=não fetal
);
```

### `internacao_infantil` (SIH)

Internações hospitalares (AIH) de crianças 0–6 anos. ~1,7M registros/ano.

```sql
CREATE TABLE saude.internacao_infantil (
    id                  bigserial PRIMARY KEY,
    ano                 smallint NOT NULL,
    mes                 smallint NOT NULL,
    fonte_id            smallint REFERENCES dim.fonte_dado(id),
    cod_municipio_res   char(6),
    cod_municipio_inter char(6),
    idade_dias          smallint,
    idade_anos          smallint,
    sexo                smallint,          -- 1=M, 3=F (padrão SIH!)
    raca_cor            smallint REFERENCES dim.raca_cor(codigo),
    diag_principal      varchar(5),        -- CID-10
    dias_permanencia    smallint,
    obito               boolean DEFAULT false,
    valor_total         numeric
);
```

### `cobertura_vacinal` (PNI)

Doses aplicadas por município, vacina e ano.

```sql
CREATE TABLE saude.cobertura_vacinal (
    cod_municipio   char(6) NOT NULL,
    ano             smallint NOT NULL,
    cod_vacina      varchar NOT NULL,
    fonte_id        smallint REFERENCES dim.fonte_dado(id),
    doses_aplicadas integer,
    populacao_alvo  integer,
    cobertura_pct   numeric,
    meta_pct        numeric,
    atingiu_meta    boolean,
    PRIMARY KEY (cod_municipio, ano, cod_vacina)
);
```

### Tabelas auxiliares

- `obito_infantil_municipio_ano` — pré-agregação de óbitos com taxas de mortalidade
- `arbovirose_municipio_ano` — dengue, zika, chikungunya por município
- `previne_brasil` — indicadores de atenção básica

---

## Schema `nutricao` — Estado Nutricional

### `sisvan_crianca` (particionada por ano)

Microdados do SISVAN — avaliação nutricional individual. ~3,5M registros/ano.

A tabela é **particionada por ano** (`sisvan_crianca_2022`, `sisvan_crianca_2023`, `sisvan_crianca_2024`, `sisvan_crianca_outros`) com uma tabela-mãe que roteia automaticamente:

```sql
CREATE TABLE nutricao.sisvan_crianca (
    id                  bigserial,
    ano                 smallint NOT NULL,
    cod_municipio       char(6) NOT NULL,
    fase_vida_codigo    smallint NOT NULL,  -- ref dim.fase_vida
    idade_anos          smallint,
    sexo                char(1),
    raca_cor            smallint,           -- ref dim.raca_cor
    peso_altura         varchar,            -- classificação P/A
    altura_idade        varchar,            -- classificação A/I
    peso_idade          varchar,            -- classificação P/I
    imc_idade           varchar,            -- classificação IMC/I
    stunting            boolean,            -- desnutrição crônica
    wasting             boolean,            -- desnutrição aguda
    overweight          boolean,            -- excesso de peso
    bolsa_familia       boolean
) PARTITION BY LIST (ano);
```

### `sisvan_municipio_ano`

Agregação por município/ano/fase_vida com percentuais de stunting, wasting e overweight.

---

## Schema `educacao` — Educação Infantil

| Tabela | PK | Descrição |
|--------|-----|-----------|
| `censo_escolar_municipio_ano` | (cod_municipio, ano) | Matrículas creche/pré-escola, por rede |
| `censo_escolar_raca_municipio_ano` | (cod_municipio, ano, raca_cor, etapa) | Matrículas por raça/cor |
| `ideb_municipio_ano` | (cod_municipio, ano, rede) | IDEB + componentes SAEB |
| `frequencia_creche` | (nivel, ano, faixa_etaria, raca_cor) | PNAD Contínua — frequência por raça |
| `indicador_docente` | (cod_municipio, ano, etapa) | AFD, DSU, IRD, ATU |
| `turma` | id (serial) | Microdados de turmas |

---

## Schema `violencia` — Violência contra Crianças

| Tabela | PK | Descrição |
|--------|-----|-----------|
| `notificacao_viva` | id (serial) | SINAN VIVA — microdados de violência notificada |
| `disque100` | id (serial) | Disque 100 — denúncias por semestre |
| `atlas_serie` | id (serial) | Atlas da Violência (IPEA) — séries históricas |
| `violencia_municipio_ano` | (cod_municipio, ano) | Agregação VIVA + Disque 100 |

---

## Schema `protecao_social` — Proteção e Assistência

| Tabela | PK | Descrição |
|--------|-----|-----------|
| `beneficios_municipio_ano` | (cod_municipio, ano, programa) | NBF (Bolsa Família) + BPC — quantidade e valor |
| `cras_atendimento` | (cod_municipio, ano, mes) | CRAS — famílias atendidas, visitas domiciliares |
| `creas_atendimento` | (cod_municipio, ano, mes) | CREAS — PAEFI, crianças vítimas |
| `suas_municipio_ano` | (cod_municipio, ano) | CRAS, conselhos tutelares, CMDCA |
| `munic_primeira_infancia` | (cod_municipio) | MUNIC/IBGE — políticas municipais para 0–6 anos |

---

## Schema `indicadores` — Views Materializadas

Views que pré-agregam dados das tabelas fato para consumo rápido pela API com segmentação por raça/cor e sexo.

### `nascido_vivo_raca_sexo`

```sql
CREATE MATERIALIZED VIEW indicadores.nascido_vivo_raca_sexo AS
SELECT
    cod_municipio_res AS cod_municipio,
    ano,
    raca_cor_mae      AS raca_cor,
    sexo,
    COUNT(*)                          AS total,
    AVG(peso_gramas)                  AS peso_medio,
    SUM(CASE WHEN baixo_peso THEN 1 ELSE 0 END) AS baixo_peso,
    SUM(CASE WHEN anomalia_congenita THEN 1 ELSE 0 END) AS anomalias,
    AVG(consultas_prenatal)           AS prenatal_medio
FROM saude.nascido_vivo
WHERE raca_cor_mae IS NOT NULL AND raca_cor_mae != 9
GROUP BY cod_municipio_res, ano, raca_cor_mae, sexo;
```

### `disparidade_raca_municipio`

View consolidada que cruza dados de nascimentos, óbitos, nutrição, violência e educação para calcular um **índice de desigualdade racial** por município:

```sql
-- Compara indicadores entre população Branca vs Preta+Parda
-- Razão > 1 indica desigualdade desfavorável para população negra
```

### Refresh

As views são atualizadas após cada ciclo de carga ETL:

```bash
# Refresh simples (bloqueia leitura brevemente)
REFRESH MATERIALIZED VIEW indicadores.nascido_vivo_raca_sexo;

# Ou via script
python etl/refresh_views.py
```

---

## Índices e Performance

### Índices Compostos (V014)

```sql
-- Padrão: (cod_municipio, ano) para todas as tabelas municipais
CREATE INDEX idx_nascido_municipio_ano_sexo
    ON saude.nascido_vivo (cod_municipio_res, ano, sexo);

CREATE INDEX idx_nascido_raca_ano
    ON saude.nascido_vivo (raca_cor_mae, ano);

-- Índices condicionais para queries frequentes
CREATE INDEX idx_nv_anomalia
    ON saude.nascido_vivo (anomalia_congenita, ano)
    WHERE anomalia_congenita = true;

CREATE INDEX idx_nv_baixo_peso
    ON saude.nascido_vivo (baixo_peso, ano)
    WHERE baixo_peso = true;
```

### Estratégia de Particionamento

A tabela `sisvan_crianca` é particionada por ano (LIST partition) para:
- Queries por ano acessam apenas a partição relevante
- Manutenção (VACUUM, reindex) por partição
- Possibilidade de drop de anos antigos sem afetar o resto

---

## Roles e Permissões (V015)

```sql
-- pi_user: acesso completo (ETL + administração)
-- pi_app:  somente leitura (API Next.js)
GRANT SELECT ON ALL TABLES IN SCHEMA
    geo, dim, saude, nutricao, educacao, violencia,
    protecao_social, indicadores
TO pi_app;
```

---

## Diagrama de Dependências entre Migrations

```mermaid
flowchart TD
    V001["V001<br/>Schemas + Extensions"] --> V002["V002<br/>geo.*"]
    V001 --> V003["V003<br/>dim.*"]
    V002 --> V004["V004<br/>nascido_vivo<br/>obito_infantil"]
    V003 --> V004
    V002 --> V005["V005<br/>CNES"]
    V002 --> V006["V006<br/>SIH + PNI"]
    V003 --> V006
    V002 --> V007["V007<br/>SISVAN"]
    V003 --> V007
    V002 --> V008["V008<br/>Censo Escolar + IDEB"]
    V002 --> V009["V009<br/>SINAN + Disque 100"]
    V003 --> V009
    V002 --> V010["V010<br/>Proteção Social"]
    V002 --> V011["V011<br/>Registro Civil"]
    V004 & V006 & V007 & V008 & V009 & V010 --> V012["V012<br/>Views Indicadores"]
    V012 --> V013["V013<br/>Views Portal"]
    V004 & V006 --> V014["V014<br/>Índices Performance"]
    V001 --> V015["V015<br/>Roles RBAC"]
    V012 --> V016["V016<br/>Segmentação Raça/Sexo"]
    V008 --> V017["V017<br/>Censo Escolar Raça"]
    V009 --> V018["V018<br/>Disque 100 Raça"]
```
