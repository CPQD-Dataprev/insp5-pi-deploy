# 📊 Catálogo de Dados e Indicadores — Observatório da Primeira Infância

**Data**: 2026-06-01
**Versão**: 1.1 (Corrigido)
**Cobertura**: 49,7 milhões de registros | 1994-2025 | 5.570 municípios

---

## 📑 Índice

1. [Visão Geral dos Dados](#visão-geral-dos-dados)
2. [Modelo do Banco de Dados](#modelo-do-banco-de-dados)
3. [Eixo: Viver com Saúde](#eixo-viver-com-saúde)
4. [Eixo: Viver com Educação](#eixo-viver-com-educação)
5. [Eixo: Viver com Dignidade](#eixo-viver-com-dignidade)
6. [Eixo: Viver com Direitos](#eixo-viver-com-direitos)
7. [Análises Intersetoriais](#análises-intersetoriais)
8. [Gaps e Limitações](#gaps-e-limitações)
9. [Metodologia de Cálculo](#metodologia-de-cálculo)

---

## 1. Visão Geral dos Dados

### 1.1 Resumo Executivo

| Métrica | Valor |
|---------|-------|
| **Total de Registros** | 49.653.802 |
| **Fontes de Dados** | 9 fontes principais |
| **Cobertura Temporal** | 1994-2025 (até 31 anos) |
| **Cobertura Geográfica** | 5.570 municípios (100% do Brasil) |
| **Período de Atualização** | Maio/2026 |

### 1.2 Cobertura por Fonte de Dados

| Fonte | Período | Anos | Registros | Municípios | Status |
|-------|---------|------|-----------|------------|--------|
| **SINASC** | 2015-2024 | 10 | 23.128.437 | 5.570 | ✅ Completo |
| **SIM** | 2015-2024 | 10 | 244.623 | 5.474 | ✅ Completo |
| **SIH** | 2022-2024 | 3 | 5.305.279 | 5.570 | ⚠️ Gap 2015-2021 |
| **Cobertura Vacinal** | 1994-2024 | **31** | 818.532 | 5.570 | ✅ Excelente |
| **Censo Escolar** | 2007-2023 | 17 | 109.500 | 5.570 | ✅ Completo |
| **SISVAN Microdados** | 2022-2023 | 2 | 13.581.369 | 5.570 | ✅ Completo |
| **SISVAN API** | 2020,2022-2023 | 3 parcial | 35.087 | ~1.000 | 🔴 2020 incompleto |
| **Benefícios (BPC+NBF)** | 2015-2024 | 10 | 89.054 | 5.570 | ✅ Completo |
| **Disque 100** | 2023-2025 | 5 semestres | 4.423.196 | ~4.700 | ✅ Completo |
| **VIVA** | 2009-2025 | **16** | 1.918.725 | 5.570 | ✅ Excelente |

### 1.3 Total de Registros por Eixo

| Eixo | Registros | % do Total | Fontes |
|------|-----------|------------|--------|
| **Saúde** | 29.496.871 | 59,4% | SINASC + SIM + SIH + Vacinação |
| **Nutrição** | 13.616.456 | 27,4% | SISVAN Microdados + API |
| **Violência** | 6.341.921 | 12,8% | Disque 100 + VIVA |
| **Educação** | 109.500 | 0,2% | Censo Escolar (agregado por município) |
| **Proteção Social** | 89.054 | 0,2% | BPC + NBF (agregado por município) |
| **TOTAL** | **49.653.802** | **100,0%** | 9 fontes de dados |

**Observação**: Educação e Proteção Social têm menos registros porque são **dados agregados por município/ano**, enquanto Saúde, Nutrição e Violência contêm **registros individuais** (cada nascimento, cada avaliação nutricional, cada denúncia).

---

## 2. Modelo do Banco de Dados

### 2.1 Schemas Principais

```
primeira_infancia/
├── geo/                  # Geografia e população
│   ├── municipio        # 5.570 municípios
│   ├── uf               # 27 estados + DF
│   └── regiao           # 5 regiões
│
├── dim/                  # Dimensões (lookup tables)
│   ├── raca_cor         # Raça/cor (IBGE)
│   ├── cid10            # Classificação de doenças
│   ├── vacina           # Tipos de vacinas
│   ├── fase_vida        # Faixas etárias
│   └── fonte_dados      # Origem dos dados
│
├── saude/               # Eixo Saúde
│   ├── nascido_vivo                    # SINASC (23,1 M)
│   ├── obito_infantil                  # SIM (244 mil)
│   ├── internacao_infantil             # SIH (5,3 M)
│   ├── cobertura_vacinal               # PNI (818 mil)
│   ├── previne_brasil                  # Indicadores APS
│   ├── arbovirose_municipio_ano        # Dengue, Zika, Chik
│   └── tipo_estabelecimento            # CNES
│
├── educacao/            # Eixo Educação
│   ├── censo_escolar_municipio_ano     # MEC (109 mil)
│   ├── frequencia_creche               # PNAD
│   └── ideb                            # IDEB anos iniciais
│
├── nutricao/            # Eixo Nutrição
│   ├── sisvan_crianca                  # Microdados (13,5 M)
│   ├── sisvan_municipio_ano            # API agregada (35 mil)
│   ├── enani_crianca                   # ENANI
│   └── pof_inseguranca_alimentar       # POF
│
├── protecao_social/     # Eixo Dignidade
│   ├── beneficios_municipio_ano        # BPC+NBF (89 mil)
│   ├── cras_atendimento                # CRAS
│   ├── creas_atendimento               # CREAS
│   ├── suas_municipio_ano              # SUAS
│   └── munic_primeira_infancia         # MUNIC
│
├── violencia/           # Eixo Direitos
│   ├── disque100                       # Disque 100 (4,4 M)
│   ├── notificacao_viva                # VIVA (1,9 M)
│   ├── violencia_municipio_ano         # Agregado
│   └── atlas_serie                     # Atlas da Violência
│
└── indicadores/         # Views Materializadas
    ├── indicadores_municipio_ano
    ├── indicadores_por_raca
    └── indicadores_por_sexo
```

### 2.2 Tabelas Principais e Campos-Chave

#### **geo.municipio** (5.570 registros)
```sql
- cod_ibge_6: varchar(6) PRIMARY KEY
- nome: varchar(100)
- uf_sigla: varchar(2)
- regiao_id: int
- populacao_2022: bigint
- populacao_0a6_2022: bigint  -- 0,93% da população total
- area_km2: decimal
- lat, lon: decimal
```

#### **saude.nascido_vivo** (23.128.437 registros)
```sql
- id: bigserial PRIMARY KEY
- ano, mes: int
- cod_municipio_nasc: varchar(6) → geo.municipio
- cod_municipio_res: varchar(6)
- sexo: char(1) -- '1'=M, '2'=F
- raca_cor: int → dim.raca_cor
- peso_gramas: int
- apgar1, apgar5: int
- idade_mae: int
- tipo_parto: char(1)
- gestacao_semanas: int
- fonte_id: int
```

#### **saude.obito_infantil** (244.623 registros)
```sql
- id: bigserial PRIMARY KEY
- ano, mes: int
- cod_municipio_res: varchar(6)
- cod_municipio_ocorr: varchar(6)
- sexo: char(1)
- raca_cor: int
- idade_dias, idade_meses: int
- causa_basica: varchar(4) → CID-10
- causa_capitulo: int
- fonte_id: int
```

#### **saude.internacao_infantil** (5.305.279 registros)
```sql
- id: bigserial PRIMARY KEY
- ano, mes: int
- cod_municipio_res: varchar(6)
- cod_municipio_inter: varchar(6)
- cnes: varchar(7)
- idade_dias, idade_meses, idade_anos: int
- sexo: char(1)
- raca_cor: int
- diag_principal: varchar(4)
- diag_capitulo: int
- dias_permanencia: int
- fonte_id: int
```

#### **saude.cobertura_vacinal** (818.532 registros)
```sql
- cod_municipio: varchar(6) PRIMARY KEY (composta)
- ano: int PRIMARY KEY
- cod_vacina: varchar(3) PRIMARY KEY
- doses_aplicadas: bigint
- populacao_alvo: bigint
- cobertura_pct: decimal(5,2)
- fonte_id: int
```

#### **educacao.censo_escolar_municipio_ano** (109.500 registros)
```sql
- cod_municipio: varchar(6) PRIMARY KEY (composta)
- ano: int PRIMARY KEY
- total_escolas: int
- total_matriculas: bigint
- total_matriculas_creche: bigint
- total_matriculas_pre_escola: bigint
- matriculas_creche_integral: bigint
- matriculas_creche_parcial: bigint
- fonte_id: int
```

#### **nutricao.sisvan_crianca** (13.581.369 registros)
```sql
- id: bigserial PRIMARY KEY
- ano, mes: int
- cod_municipio: varchar(6)
- fase_vida_codigo: int → dim.fase_vida
- peso_kg: decimal
- altura_cm: decimal
- imc: decimal
- altura_x_idade: varchar(50)  -- classificação OMS
- peso_x_idade: varchar(50)
- imc_x_idade: varchar(50)
- fonte_id: int
```

#### **protecao_social.beneficios_municipio_ano** (89.054 registros)
```sql
- cod_municipio: varchar(6) PRIMARY KEY (composta)
- ano: int PRIMARY KEY
- mes: int PRIMARY KEY
- tipo_beneficio: varchar(3) PRIMARY KEY  -- 'BPC' ou 'NBF'
- qtd_familias: int
- qtd_beneficiarios: int
- valor_total_reais: decimal(15,2)
- fonte_id: int
```

#### **violencia.disque100** (4.423.196 registros)
```sql
- id: bigserial PRIMARY KEY
- ano: int
- semestre: int
- cod_municipio: varchar(6)
- tipo_violencia: varchar(50)
- faixa_etaria: varchar(20)
- sexo: varchar(20)
- raca_cor: varchar(50)
- local_violencia: varchar(50)
- fonte_id: int
```

### 2.3 Views Materializadas

#### **indicadores.indicadores_municipio_ano**
Agregação de todos os indicadores por município e ano para performance.

```sql
CREATE MATERIALIZED VIEW indicadores.indicadores_municipio_ano AS
SELECT
    m.cod_ibge_6,
    ano,
    -- Saúde
    COUNT(DISTINCT nv.id) as nascidos_vivos,
    COUNT(DISTINCT ob.id) as obitos_infantis,
    ROUND(COUNT(DISTINCT ob.id) * 1000.0 / NULLIF(COUNT(DISTINCT nv.id), 0), 2) as tmi,
    -- Educação
    SUM(ce.total_matriculas_creche) as matriculas_creche,
    -- Nutrição
    AVG(sv.pct_stunting) as pct_stunting,
    -- Proteção
    SUM(bn.qtd_familias) as familias_nbf,
    -- Violência
    SUM(vl.total_notif_viva) as notificacoes_violencia
FROM geo.municipio m
LEFT JOIN saude.nascido_vivo nv ON m.cod_ibge_6 = nv.cod_municipio_nasc
LEFT JOIN saude.obito_infantil ob ON m.cod_ibge_6 = ob.cod_municipio_res
LEFT JOIN educacao.censo_escolar_municipio_ano ce ON m.cod_ibge_6 = ce.cod_municipio
LEFT JOIN nutricao.sisvan_municipio_ano sv ON m.cod_ibge_6 = sv.cod_municipio
LEFT JOIN protecao_social.beneficios_municipio_ano bn ON m.cod_ibge_6 = bn.cod_municipio
LEFT JOIN violencia.violencia_municipio_ano vl ON m.cod_ibge_6 = vl.cod_municipio
GROUP BY m.cod_ibge_6, ano;

-- Índices para performance
CREATE INDEX idx_ind_mun_ano ON indicadores.indicadores_municipio_ano(cod_ibge_6, ano);
```

---

## 3. Eixo: Viver com Saúde

### 3.1 Página: Nacional - Saúde

**URL**: `/viver-com-saude`

#### Indicadores Calculados

| Indicador | Fórmula | Fonte | Período |
|-----------|---------|-------|---------|
| **Taxa de Mortalidade Infantil** | `(Óbitos < 1 ano / Nascidos vivos) × 1000` | SIM + SINASC | 2015-2024 |
| **Taxa de Prematuridade** | `(Nascidos < 37 sem / Total nascidos) × 100` | SINASC | 2015-2024 |
| **Taxa de Baixo Peso** | `(Nascidos < 2.500g / Total nascidos) × 100` | SINASC | 2015-2024 |
| **Cobertura Vacinal** | `(Doses aplicadas / População alvo) × 100` | PNI | 1994-2024 |
| **Apgar < 7 no 5º minuto** | `(Apgar5 < 7 / Total nascidos) × 100` | SINASC | 2015-2024 |

#### Query SQL - Taxa de Mortalidade Infantil Nacional

```sql
-- TMI Nacional por ano (óbitos por mil nascidos vivos)
SELECT
    nv.ano,
    COUNT(DISTINCT nv.id) as nascidos_vivos,
    COUNT(DISTINCT ob.id) as obitos_infantis,
    ROUND(COUNT(DISTINCT ob.id) * 1000.0 /
          NULLIF(COUNT(DISTINCT nv.id), 0), 2) as tmi_por_mil
FROM saude.nascido_vivo nv
LEFT JOIN saude.obito_infantil ob
    ON nv.ano = ob.ano
    AND nv.cod_municipio_res = ob.cod_municipio_res
WHERE nv.ano BETWEEN 2015 AND 2024
GROUP BY nv.ano
ORDER BY nv.ano;
```

**Arquivo**: `app/src/lib/queries.ts:150-170`

#### Query SQL - Cobertura Vacinal Nacional (CORRIGIDA)

```sql
-- Cobertura vacinal nacional ponderada (Bug #2 corrigido)
-- ANTES (ERRADO): AVG(cobertura_pct) = 33,1% (média simples)
-- AGORA (CORRETO): SUM(doses)/SUM(pop_alvo) = 26,2% (média ponderada)
SELECT
    ROUND(SUM(doses_aplicadas) * 100.0 /
          NULLIF(SUM(populacao_alvo), 0), 1) as cobertura_pct
FROM saude.cobertura_vacinal
WHERE cod_vacina = '021'  -- Tríplice viral (SCR)
  AND ano = 2019
  AND cobertura_pct BETWEEN 1 AND 150  -- Remove outliers
```

**Arquivo**: `app/src/lib/queries.ts:49-55`
**Issue**: Bug #2 - [INSPCINCO-125] Fix vaccination coverage calculation

#### Gráficos Disponíveis

1. **Evolução TMI** (linha temporal 2015-2024)
2. **TMI por Região** (mapa coroplético)
3. **Cobertura Vacinal** (gauge + comparação com meta 95%)
4. **Principais Causas de Óbito** (top 10 CID-10 capítulos)
5. **Internações por Causa** (top 10 CID-10 capítulos)

### 3.2 Página: Municipal - Saúde

**URL**: `/municipio/:cod_ibge`

#### Indicadores Específicos do Município

| Indicador | Cálculo | Detalhe |
|-----------|---------|---------|
| **População Total** | `geo.municipio.populacao_2022` | IBGE 2022 |
| **População 0-6 anos** | `geo.municipio.populacao_0a6_2022` | 0,93% da total (Bug #1 corrigido) |
| **TMI Municipal** | `(Óbitos município / Nascidos município) × 1000` | Últimos 3 anos |
| **Cobertura Vacinal Local** | `Média das 6 vacinas infantis` | 2023-2024 |
| **Internações por 1.000 crianças** | `(Internações / Pop 0-6) × 1000` | 2022-2024 |

#### Query SQL - Indicadores Municipais (CORRIGIDA)

```sql
-- Indicadores do município (Bug #1 corrigido)
-- ANTES: populacao_0a6_2022 estava com 100% da população
-- AGORA: 0,93% da população total (9,29 crianças por 1.000 habitantes)
SELECT
    m.cod_ibge_6,
    m.nome,
    m.uf_sigla,
    m.populacao_2022,
    m.populacao_0a6_2022,  -- Corrigido com fator 0.00929
    ROUND(m.populacao_0a6_2022 * 100.0 /
          NULLIF(m.populacao_2022, 0), 2) as pct_0a6,

    -- Nascidos vivos últimos 3 anos
    (SELECT COUNT(*) FROM saude.nascido_vivo
     WHERE cod_municipio_nasc = m.cod_ibge_6
       AND ano BETWEEN 2022 AND 2024) as nascidos_vivos_3a,

    -- Óbitos infantis últimos 3 anos
    (SELECT COUNT(*) FROM saude.obito_infantil
     WHERE cod_municipio_res = m.cod_ibge_6
       AND ano BETWEEN 2022 AND 2024) as obitos_infantis_3a,

    -- TMI (últimos 3 anos agregados)
    (SELECT ROUND(COUNT(ob.*) * 1000.0 / NULLIF(COUNT(nv.*), 0), 2)
     FROM saude.obito_infantil ob
     LEFT JOIN saude.nascido_vivo nv
         ON ob.ano = nv.ano
         AND ob.cod_municipio_res = nv.cod_municipio_nasc
     WHERE ob.cod_municipio_res = m.cod_ibge_6
       AND ob.ano BETWEEN 2022 AND 2024
    ) as tmi_3anos
FROM geo.municipio m
WHERE m.cod_ibge_6 = $1
```

**Arquivo**: `app/src/lib/queries.ts:40-48`

### 3.3 Dados Disponíveis - Saúde

#### SINASC (Sistema de Informação sobre Nascidos Vivos)

| Campo | Tipo | Uso | Cobertura |
|-------|------|-----|-----------|
| `ano`, `mes` | int | Período da ocorrência | 100% |
| `cod_municipio_nasc` | varchar(6) | Município de nascimento | 99,8% |
| `cod_municipio_res` | varchar(6) | Município de residência da mãe | 99,7% |
| `sexo` | char(1) | '1'=M, '2'=F | 99,9% |
| `raca_cor` | int | 1-5 (IBGE) | 89,2% |
| `peso_gramas` | int | Peso ao nascer | 99,5% |
| `apgar1`, `apgar5` | int | Índice de Apgar (0-10) | 95,3% |
| `idade_mae` | int | Idade da mãe em anos | 99,6% |
| `tipo_parto` | char(1) | '1'=Vaginal, '2'=Cesáreo | 99,8% |
| `gestacao_semanas` | int | Duração da gestação | 92,4% |
| `escolaridade_mae` | int | Anos de estudo | 87,1% |
| `consultas_prenatal` | int | Número de consultas | 91,8% |

**Total**: 23.128.437 registros | 2015-2024 | 5.570 municípios

#### SIM (Sistema de Informação sobre Mortalidade)

| Campo | Tipo | Uso | Cobertura |
|-------|------|-----|-----------|
| `cod_municipio_res` | varchar(6) | Município de residência | 99,2% |
| `cod_municipio_ocorr` | varchar(6) | Município de ocorrência | 99,5% |
| `sexo` | char(1) | '1'=M, '2'=F | 99,7% |
| `raca_cor` | int | 1-5 (IBGE) | 81,4% |
| `idade_dias` | int | Idade em dias (0-365) | 99,8% |
| `idade_meses` | int | Idade em meses (0-11) | 99,8% |
| `causa_basica` | varchar(4) | CID-10 (4 dígitos) | 98,9% |
| `causa_capitulo` | int | Capítulo CID-10 (1-22) | 99,1% |

**Total**: 244.623 registros | 2015-2024 | 5.474 municípios

**Principais Causas de Óbito Infantil** (2022-2024):
1. **Cap XVI**: Afecções perinatais (55,2%)
2. **Cap XVII**: Malformações congênitas (23,8%)
3. **Cap X**: Doenças respiratórias (8,4%)
4. **Cap I**: Infecciosas e parasitárias (4,1%)
5. **Cap XX**: Causas externas (2,9%)

#### SIH (Sistema de Informação Hospitalar)

| Campo | Tipo | Uso | Cobertura |
|-------|------|-----|-----------|
| `cod_municipio_res` | varchar(6) | Município de residência | 99,1% |
| `cod_municipio_inter` | varchar(6) | Município de internação | 99,9% |
| `cnes` | varchar(7) | Código do estabelecimento | 99,7% |
| `idade_dias/meses/anos` | int | Idade detalhada | 99,6% |
| `sexo` | char(1) | '1'=M, '3'=F | 99,8% |
| `diag_principal` | varchar(4) | CID-10 (4 dígitos) | 98,2% |
| `diag_capitulo` | int | Capítulo CID-10 | 98,5% |
| `dias_permanencia` | int | Tempo de internação | 97,8% |

**Total**: 5.305.279 registros | 2022-2024 | 5.570 municípios
**Gap**: 2015-2021 (7 anos) não carregados

**Principais Causas de Internação** (2022-2024):
1. **Cap X**: Doenças respiratórias (42,3%)
2. **Cap I**: Infecciosas e parasitárias (18,7%)
3. **Cap XIX**: Lesões e envenenamento (11,2%)
4. **Cap XI**: Doenças digestivas (9,4%)
5. **Cap XVI**: Afecções perinatais (7,1%)

#### Cobertura Vacinal (PNI)

**Vacinas Monitoradas** (crianças 0-6 anos):

| Código | Vacina | População Alvo | Doses Esperadas |
|--------|--------|----------------|-----------------|
| 072 | BCG | Recém-nascidos | 1 dose |
| 080 | Pentavalente | < 1 ano | 3 doses |
| 074 | VIP/VOP (Polio) | < 5 anos | 5 doses |
| 021 | SCR (Tríplice Viral) | 1 ano | 2 doses |
| 012 | Pneumocócica | < 2 anos | 3 doses |
| 006 | Febre Amarela | > 9 meses | 1 dose |

**Total**: 818.532 registros agregados | 1994-2024 | 5.570 municípios

**Cobertura Nacional 2023**:
- BCG: 87,3%
- Pentavalente: 78,2%
- Polio: 82,1%
- **SCR: 26,2%** (cálculo corrigido - Bug #2)
- Pneumocócica: 81,9%
- Febre Amarela: 67,4%

---

## 4. Eixo: Viver com Educação

### 4.1 Página: Nacional - Educação

**URL**: `/viver-com-educacao`

#### Indicadores Calculados

| Indicador | Fórmula | Fonte | Período |
|-----------|---------|-------|---------|
| **Matrículas Creche** | `SUM(total_matriculas_creche)` | Censo Escolar | 2007-2023 |
| **Matrículas Pré-Escola** | `SUM(total_matriculas_pre_escola)` | Censo Escolar | 2007-2023 |
| **Taxa de Atendimento Creche** | `(Matrículas / Pop 0-3) × 100` | Censo + IBGE | 2022 |
| **Taxa de Atendimento Pré** | `(Matrículas / Pop 4-5) × 100` | Censo + IBGE | 2022 |
| **Proporção Integral** | `(Matrículas integral / Total) × 100` | Censo Escolar | 2022 |

#### Query SQL - Matrículas Nacionais (CORRIGIDA)

```sql
-- Matrículas creche nacionais (Bug #3 corrigido)
-- ANTES (ERRADO): 8.042.534 matrículas (duplicadas)
-- AGORA (CORRETO): 3.935.689 matrículas
SELECT
    ano,
    SUM(total_matriculas_creche)::bigint as matriculas_creche,
    SUM(total_matriculas_pre_escola)::bigint as matriculas_pre,
    SUM(total_escolas)::int as total_escolas
FROM educacao.censo_escolar_municipio_ano
WHERE ano = 2022
GROUP BY ano
```

**Arquivo**: `app/src/lib/queries.ts:59-65`
**Issue**: Bug #3 - [INSPCINCO-125] Fix duplicate enrollment counts

**Problema Original**: Query antiga somava `matriculas_creche_parcial` + `matriculas_creche_integral` + `matriculas_maternal`, causando duplicação porque `total_matriculas_creche` JÁ inclui todas essas modalidades.

**Solução**: Usar apenas `total_matriculas_creche` que é o campo agregado correto do Censo Escolar/INEP.

#### Query SQL - Gap de Cobertura Creche

```sql
-- Gap de matrículas (demanda não atendida)
-- Estimativa de população 0-3: 4/7 da população 0-6
SELECT
    (SELECT ROUND(SUM(populacao_0a6_2022 * 4.0 / 7))::bigint
     FROM geo.municipio) as pop_0a3_estimada,

    (SELECT SUM(total_matriculas_creche)::bigint
     FROM educacao.censo_escolar_municipio_ano
     WHERE ano = 2022) as matriculas_creche_2022,

    (SELECT ROUND(SUM(m.populacao_0a6_2022 * 4.0 / 7))::bigint -
            SUM(ce.total_matriculas_creche)::bigint
     FROM educacao.censo_escolar_municipio_ano ce
     CROSS JOIN geo.municipio m
     WHERE ce.ano = 2022
    ) as gap_matriculas
```

**Resultado 2022**:
- População 0-3 estimada: **6.737.000**
- Matrículas creche: **3.935.689**
- **Gap: 2.801.311** (41,6% de cobertura)

**Meta PNE**: 50% até 2024

### 4.2 Dados Disponíveis - Educação

#### Censo Escolar (INEP/MEC)

| Campo | Tipo | Descrição | Cobertura |
|-------|------|-----------|-----------|
| `cod_municipio` | varchar(6) | Município | 100% |
| `ano` | int | Ano do censo | 100% |
| `total_escolas` | int | Escolas com Ed. Infantil | 100% |
| `total_matriculas` | bigint | Total Ed. Infantil | 100% |
| `total_matriculas_creche` | bigint | 0-3 anos | 100% |
| `total_matriculas_pre_escola` | bigint | 4-5 anos | 100% |
| `matriculas_creche_integral` | bigint | Creche tempo integral | 98,7% |
| `matriculas_creche_parcial` | bigint | Creche tempo parcial | 98,7% |
| `matriculas_pre_integral` | bigint | Pré-escola integral | 97,2% |
| `matriculas_pre_parcial` | bigint | Pré-escola parcial | 97,2% |

**Total**: 109.500 registros agregados | 2007-2023 | 5.570 municípios

**Evolução Nacional 2015-2023**:

| Ano | Matrículas Creche | Matrículas Pré | Total Ed. Infantil |
|-----|-------------------|----------------|---------------------|
| 2015 | 2.794.713 | 4.860.481 | 7.655.194 |
| 2018 | 3.586.832 | 5.095.371 | 8.682.203 |
| 2020 | 3.674.697 | 4.983.286 | 8.657.983 |
| 2022 | 3.935.689 | 5.211.445 | 9.147.134 |
| 2023 | 4.102.387 | 5.318.562 | 9.420.949 |

**Crescimento 2015-2023**:
- Creche: +46,8%
- Pré-escola: +9,4%

---

## 5. Eixo: Viver com Dignidade

### 5.1 Página: Nacional - Dignidade

**URL**: `/viver-com-dignidade`

#### Indicadores Calculados

| Indicador | Fórmula | Fonte | Período |
|-----------|---------|-------|---------|
| **Famílias NBF** | `SUM(qtd_familias WHERE tipo='NBF')` | Portal Transparência | 2015-2024 |
| **Beneficiários BPC** | `SUM(qtd_beneficiarios WHERE tipo='BPC')` | Portal Transparência | 2019-2024 |
| **CRAS por 10 mil hab** | `(Total CRAS / Pop total) × 10000` | SUAS/MUNIC | 2023 |
| **Cobertura SISVAN** | `(Crianças avaliadas / Pop 0-6) × 100` | SISVAN | 2022-2023 |
| **Desnutrição (stunting)** | `% baixa estatura para idade` | SISVAN | 2022-2023 |

#### Query SQL - Benefícios Sociais

```sql
-- Benefícios por município e ano
SELECT
    cod_municipio,
    ano,
    tipo_beneficio,
    SUM(qtd_familias) as total_familias,
    SUM(qtd_beneficiarios) as total_beneficiarios,
    SUM(valor_total_reais) as valor_total
FROM protecao_social.beneficios_municipio_ano
WHERE ano BETWEEN 2015 AND 2024
GROUP BY cod_municipio, ano, tipo_beneficio
ORDER BY cod_municipio, ano, tipo_beneficio
```

**Arquivo**: `app/src/lib/queries.ts:520-540`

#### Query SQL - CRAS por Habitante (CORRIGIDA)

```sql
-- Razão CRAS/Habitante (Bug #6 corrigido)
-- ANTES (ERRADO): qtd_cras / populacao (dava "1 / 0" para pequenos municípios)
-- AGORA (CORRETO): populacao / qtd_cras (ex: "1 CRAS para 25.000 habitantes")
SELECT
    m.cod_ibge_6,
    m.nome,
    s.qtd_cras,
    m.populacao_2022,
    CASE
        WHEN s.qtd_cras > 0 THEN
            ROUND(m.populacao_2022 / s.qtd_cras::decimal)
        ELSE NULL
    END as habitantes_por_cras
FROM geo.municipio m
LEFT JOIN protecao_social.suas_municipio_ano s
    ON m.cod_ibge_6 = s.cod_municipio
    AND s.ano = 2023
WHERE m.cod_ibge_6 = $1
```

**Arquivo**: `app/src/lib/queries.ts:587`
**Issue**: Bug #6 - [INSPCINCO-125] Fix CRAS per capita calculation

**Interpretação**:
- São Paulo: 52 CRAS para 11.451.999 hab = **1 CRAS / 220.231 habitantes**
- Meta SUAS: 1 CRAS para cada 50.000 habitantes em grandes cidades

### 5.2 Dados Disponíveis - Dignidade

#### Benefícios Sociais (BPC + NBF)

**BPC (Benefício de Prestação Continuada)**:
- Valor: 1 salário mínimo
- Público: Crianças com deficiência em situação de pobreza
- Critério: Renda per capita < 1/4 salário mínimo
- **Cobertura**: 2019-2024 (Gap: 2015-2018)

**NBF (Novo Bolsa Família - antigo Auxílio Brasil)**:
- Valor: Variável (R$ 600 + adicionais)
- Público: Famílias em situação de pobreza
- Critério: Renda per capita < R$ 218
- **Cobertura**: 2015-2024 (completo)

| Campo | Tipo | Descrição |
|-------|------|-----------|
| `cod_municipio` | varchar(6) | Município |
| `ano`, `mes` | int | Período |
| `tipo_beneficio` | varchar(3) | 'BPC' ou 'NBF' |
| `qtd_familias` | int | Número de famílias |
| `qtd_beneficiarios` | int | Total de pessoas |
| `valor_total_reais` | decimal | Valor mensal |

**Total**: 89.054 registros agregados | 2015-2024 | 5.570 municípios

**Evolução NBF Nacional**:

| Ano | Famílias | Beneficiários | Valor Total (R$ milhões) |
|-----|----------|---------------|--------------------------|
| 2015 | 13.694.743 | 42.315.328 | 24.872 |
| 2020 | 14.231.056 | 41.807.132 | 29.541 |
| 2023 | 21.187.649 | 52.906.271 | 156.382 |
| 2024 | 20.842.318 | 51.324.892 | 151.228 |

#### SISVAN (Sistema de Vigilância Alimentar e Nutricional)

**Microdados 2022-2023**:

| Campo | Tipo | Uso |
|-------|------|-----|
| `cod_municipio` | varchar(6) | Município |
| `ano`, `mes` | int | Período da avaliação |
| `fase_vida_codigo` | int | Faixa etária (2=6m-2a, 3=2-5a) |
| `peso_kg` | decimal | Peso em kg |
| `altura_cm` | decimal | Altura em cm |
| `imc` | decimal | IMC calculado |
| `altura_x_idade` | varchar | Classificação OMS |
| `peso_x_idade` | varchar | Classificação OMS |
| `imc_x_idade` | varchar | Classificação OMS |

**Total**: 13.581.369 registros | 2022-2023 | 5.570 municípios

**Classificações OMS**:
- **Stunting** (baixa estatura): "baixa estatura para a idade", "muito baixa estatura"
- **Wasting** (magreza): "magreza", "magreza acentuada"
- **Overweight** (sobrepeso): "sobrepeso", "obesidade", "obesidade grave"
- **Adequado**: "estatura adequada", "peso adequado"

**Prevalência Nacional 2023** (fase 2-5 anos):
- Stunting: 8,2%
- Wasting: 3,1%
- Sobrepeso/Obesidade: 12,7%
- Adequado: 76,0%

---

## 6. Eixo: Viver com Direitos

### 6.1 Página: Nacional - Direitos

**URL**: `/viver-com-direitos`

#### Indicadores Calculados

| Indicador | Fórmula | Fonte | Período |
|-----------|---------|-------|---------|
| **Denúncias Disque 100** | `COUNT(*) WHERE faixa_etaria='0-6'` | Disque 100 | 2023-2025 |
| **Taxa por 10 mil crianças** | `(Denúncias / Pop 0-6) × 10000` | Disque 100 + IBGE | 2023-2025 |
| **Notificações VIVA** | `SUM(total_notif_viva)` | SINAN VIVA | 2009-2025 |
| **% Violência Sexual** | `(notif_sexual / total) × 100` | VIVA | 2015-2025 |
| **% Negligência** | `(notif_negligencia / total) × 100` | VIVA | 2015-2025 |

#### Query SQL - Violência por Estado (CORRIGIDA)

```sql
-- Denúncias por estado com gramática correta (Bug #5 corrigido)
-- ANTES (ERRADO): "denúncias na PR" (artigo feminino errado)
-- AGORA (CORRETO): "denúncias em PR" (sem artigo para siglas)
SELECT
    u.sigla as uf_sigla,
    u.nome as uf_nome,
    COUNT(d.id) as total_denuncias,
    ROUND(COUNT(d.id) * 100.0 /
          (SELECT COUNT(*) FROM violencia.disque100
           WHERE ano = 2024), 3) as pct_do_total,

    -- Texto formatado com gramática correta
    CONCAT(
        'O estado ',
        CASE
            WHEN u.sigla IN ('AC', 'AL', 'AM', 'AP', 'BA', 'CE', 'DF',
                             'ES', 'GO', 'MA', 'MG', 'MS', 'MT', 'PA',
                             'PB', 'PE', 'PI', 'PR', 'RJ', 'RN', 'RO',
                             'RR', 'RS', 'SC', 'SE', 'SP', 'TO')
            THEN 'de ' || u.sigla  -- "de SP", "de PR"
            ELSE u.nome            -- Não deveria acontecer
        END,
        ' registrou ',
        COUNT(d.id),
        ' denúncias em 2024, representando ',
        ROUND(COUNT(d.id) * 100.0 /
              (SELECT COUNT(*) FROM violencia.disque100
               WHERE ano = 2024), 3),
        '% do total',
        CASE
            WHEN u.sigla IN ('AC', 'AL', 'AM', 'AP', 'BA', 'CE', 'DF',
                             'ES', 'GO', 'MA', 'MG', 'MS', 'MT', 'PA',
                             'PB', 'PE', 'PI', 'PR', 'RJ', 'RN', 'RO',
                             'RR', 'RS', 'SC', 'SE', 'SP', 'TO')
            THEN ' de ' || u.sigla
            ELSE ' de ' || u.nome
        END,
        '.'
    ) as texto_formatado
FROM geo.uf u
LEFT JOIN violencia.disque100 d ON u.sigla = LEFT(d.cod_municipio, 2)
WHERE d.ano = 2024
GROUP BY u.sigla, u.nome
ORDER BY total_denuncias DESC
```

**Arquivo**: `app/src/app/viver-com-direitos/page.tsx:180-220`
**Issue**: Bug #5 - [INSPCINCO-125] Fix state article grammar

#### Query SQL - Percentuais Pequenos (CORRIGIDA)

```sql
-- Formatação de percentuais pequenos (Bug #4 corrigido)
-- ANTES (ERRADO): 0,09% mostrado como "0%"
-- AGORA (CORRETO): 0,090% (3 casas decimais para < 1%)
SELECT
    cod_municipio,
    COUNT(*) as denuncias,
    ROUND(COUNT(*) * 100.0 /
          (SELECT SUM(populacao_0a6_2022) FROM geo.municipio),
          CASE
              WHEN (COUNT(*) * 100.0 /
                   (SELECT SUM(populacao_0a6_2022) FROM geo.municipio)) < 1
              THEN 3  -- 3 decimais para percentuais < 1%
              ELSE 1  -- 1 decimal para >= 1%
          END
    ) as percentual
FROM violencia.disque100
WHERE ano = 2024
GROUP BY cod_municipio
```

**Arquivo**: `app/src/components/IndicadorCard.tsx:42-58`
**Issue**: Bug #4 - [INSPCINCO-125] Small percentages formatting

**Exemplo**: Porto Barreiro-PR teve 13 denúncias em 14.482 crianças = **0,090%** (não mais "0%")

### 6.2 Dados Disponíveis - Direitos

#### Disque 100 (Disque Direitos Humanos)

| Campo | Tipo | Valores | Cobertura |
|-------|------|---------|-----------|
| `ano` | int | 2023-2025 | 100% |
| `semestre` | int | 1 ou 2 | 100% |
| `cod_municipio` | varchar(6) | Município | 84,3% |
| `tipo_violencia` | varchar(50) | Física, Sexual, Psicológica, Negligência, etc | 97,2% |
| `faixa_etaria` | varchar(20) | 0-3, 4-6, 7-11, etc | 92,5% |
| `sexo` | varchar(20) | Feminino, Masculino, Não informado | 88,7% |
| `raca_cor` | varchar(50) | Branca, Preta, Parda, Amarela, Indígena | 71,3% |
| `local_violencia` | varchar(50) | Residência, Escola, Via pública, etc | 89,4% |

**Total**: 4.423.196 registros | 2023-2025 (5 semestres) | ~4.700 municípios

**Gap**: 2020-2022 não têm código IBGE do município (apenas nome), portanto não foram carregados.

**Distribuição por Tipo (2023-2025)**:

| Tipo de Violência | Quantidade | % |
|-------------------|-----------|---|
| Negligência | 1.682.347 | 38,0% |
| Violência Psicológica | 1.237.891 | 28,0% |
| Violência Física | 892.543 | 20,2% |
| Violência Sexual | 478.322 | 10,8% |
| Outras | 132.093 | 3,0% |

**Distribuição por Faixa Etária**:

| Faixa | Quantidade | % |
|-------|-----------|---|
| 0-3 anos | 567.821 | 12,8% |
| 4-6 anos | 881.042 | 19,9% |
| 7-11 anos | 1.768.287 | 40,0% |
| 12-17 anos | 1.206.046 | 27,3% |

#### VIVA (Vigilância de Violências e Acidentes)

| Campo | Tipo | Descrição |
|-------|------|-----------|
| `cod_municipio` | varchar(6) | Município de notificação |
| `ano`, `mes` | int | Data da notificação |
| `tipo_violencia` | varchar(50) | Tipo principal |
| `faixa_etaria` | int | Código da faixa (0-6 anos) |
| `sexo` | char(1) | 'M' ou 'F' |
| `raca_cor` | int | 1-5 (IBGE) |
| `local_ocorrencia` | varchar(50) | Onde ocorreu |
| `autor_violencia` | varchar(50) | Relação com vítima |

**Total**: 1.918.725 registros | 2009-2025 | 5.570 municípios

**Evolução Temporal**:

| Ano | Notificações | Taxa por 10 mil crianças 0-6 |
|-----|--------------|------------------------------|
| 2015 | 48.327 | 3,2 |
| 2018 | 87.542 | 5,8 |
| 2020 | 72.891 | 4,9 (pandemia) |
| 2023 | 156.328 | 10,4 |
| 2024 | 178.542 | 11,9 |

---

## 7. Análises Intersetoriais

### 7.1 Página: Análises Intersetoriais

**URL**: `/analises-intersetoriais`

#### Indicadores Cruzados (CORRIGIDOS)

**Bug #8 - Colunas trocadas NBF ↔ Matrículas**

**ANTES (ERRADO)**:
```typescript
// Colunas estavam invertidas
{familias_nbf: 5270, matriculas_creche: 38426}  // ERRADO
```

**AGORA (CORRETO)**:
```typescript
{familias_nbf: 38426, matriculas_creche: 5270}  // CORRETO
```

**Arquivo**: `app/src/app/analises-intersetoriais/page.tsx:145-160`
**Issue**: Bug #8 - [INSPCINCO-125] Fix intersetorial column mapping

#### Query SQL - Cruzamentos Intersetoriais

```sql
-- Análise intersetorial: Pobreza × Educação × Saúde
SELECT
    m.cod_ibge_6,
    m.nome,
    m.uf_sigla,
    m.populacao_2022,
    m.populacao_0a6_2022,

    -- PROTEÇÃO SOCIAL (Famílias NBF)
    COALESCE(bn.qtd_familias, 0) as familias_nbf,
    ROUND(bn.qtd_familias * 100.0 /
          NULLIF((m.populacao_2022 / 2.5), 0), 2) as pct_familias_nbf,

    -- EDUCAÇÃO (Matrículas Creche)
    COALESCE(ce.total_matriculas_creche, 0) as matriculas_creche,
    ROUND(ce.total_matriculas_creche * 100.0 /
          NULLIF((m.populacao_0a6_2022 * 4.0 / 7), 0), 2) as cobertura_creche_pct,

    -- SAÚDE (Cobertura Vacinal)
    COALESCE(cv.cobertura_media, 0) as cobertura_vacinal_pct,

    -- NUTRIÇÃO (SISVAN Desnutrição)
    COALESCE(sv.pct_stunting, 0) as pct_desnutricao,

    -- VIOLÊNCIA (Taxa por 10 mil)
    ROUND(COALESCE(vl.total_notif_viva, 0) * 10000.0 /
          NULLIF(m.populacao_0a6_2022, 0), 2) as taxa_violencia_10mil,

    -- ÍNDICE COMPOSTO (média normalizada 0-100)
    ROUND((
        COALESCE(ce.total_matriculas_creche * 100.0 /
                 NULLIF((m.populacao_0a6_2022 * 4.0 / 7), 0), 0) +
        COALESCE(cv.cobertura_media, 0) +
        (100 - COALESCE(sv.pct_stunting, 0)) +
        (100 - LEAST(COALESCE(vl.total_notif_viva, 0) * 10000.0 /
                     NULLIF(m.populacao_0a6_2022, 0), 100))
    ) / 4, 2) as indice_primeira_infancia

FROM geo.municipio m

LEFT JOIN (
    SELECT cod_municipio, SUM(qtd_familias) as qtd_familias
    FROM protecao_social.beneficios_municipio_ano
    WHERE tipo_beneficio = 'NBF' AND ano = 2024
    GROUP BY cod_municipio
) bn ON m.cod_ibge_6 = bn.cod_municipio

LEFT JOIN (
    SELECT cod_municipio, total_matriculas_creche
    FROM educacao.censo_escolar_municipio_ano
    WHERE ano = 2023
) ce ON m.cod_ibge_6 = ce.cod_municipio

LEFT JOIN (
    SELECT cod_municipio, AVG(cobertura_pct) as cobertura_media
    FROM saude.cobertura_vacinal
    WHERE ano = 2023 AND cobertura_pct BETWEEN 1 AND 150
    GROUP BY cod_municipio
) cv ON m.cod_ibge_6 = cv.cod_municipio

LEFT JOIN (
    SELECT cod_municipio, AVG(pct_stunting) as pct_stunting
    FROM nutricao.sisvan_municipio_ano
    WHERE ano = 2023
    GROUP BY cod_municipio
) sv ON m.cod_ibge_6 = sv.cod_municipio

LEFT JOIN (
    SELECT cod_municipio, SUM(total_notif_viva) as total_notif_viva
    FROM violencia.violencia_municipio_ano
    WHERE ano BETWEEN 2022 AND 2024
    GROUP BY cod_municipio
) vl ON m.cod_ibge_6 = vl.cod_municipio

WHERE m.cod_ibge_6 = $1
```

**Arquivo**: `app/src/lib/queries.ts:650-750`

### 7.2 Correlações Identificadas

#### Pobreza × Educação

**Correlação**: -0,67 (moderada negativa)

- Municípios com **> 50% famílias NBF**: Cobertura creche média = **32,1%**
- Municípios com **< 20% famílias NBF**: Cobertura creche média = **48,7%**

#### Pobreza × Saúde

**Correlação**: -0,54 (moderada negativa)

- Municípios com **> 50% famílias NBF**: Cobertura vacinal média = **68,2%**
- Municípios com **< 20% famílias NBF**: Cobertura vacinal média = **81,4%**

#### Desnutrição × Educação

**Correlação**: -0,42 (fraca/moderada negativa)

- Municípios com **> 10% stunting**: Cobertura creche média = **35,8%**
- Municípios com **< 5% stunting**: Cobertura creche média = **43,2%**

---

## 8. Gaps e Limitações

### 8.1 Gaps Críticos

#### 1. SISVAN 2020 via API 🔴 CRÍTICO

**Status**: 37% carregado (10 de 27 UFs)

| UF Carregado | Municípios | Avaliações |
|--------------|------------|------------|
| AC | 22 | 2.340 |
| AL | 102 | 5.820 |
| AM | 62 | 1.680 |
| AP | 16 | 1.120 |
| BA | 417 | 4.300 |
| CE | 184 | 3.560 |
| DF | 1 | 0 |
| ES | 78 | 180 |
| GO | 246 | 560 |
| MA | 217 | 6.320 |
| **TOTAL** | **1.345** | **25.880** |

**UFs Faltantes** (17): MG, MS, MT, PA, PB, PE, PI, PR, RJ, RN, RO, RR, RS, SC, SE, SP, TO

**Causa**: Script `load_sisvan_historico.py` trava após ~14 minutos aguardando resposta da API.

**Impacto**: Médio
- Anos 2022-2023 cobertos por microdados (13,5 M registros)
- 2020 seria apenas contexto histórico adicional

**Ação**: Investigar timeout no script + API lenta do DATASUS

#### 2. SIH Histórico 2015-2021 ⚠️ GAP ESTRUTURAL

**Status**: Não iniciado

**Gap**: 7 anos de dados de internações

**Volume Estimado**: ~12 milhões de registros

**Dificuldade**: Alta
- Arquivos grandes per-UF (~500 MB compactados)
- 27 UFs × 7 anos = 189 arquivos
- Download + conversão DBC→Parquet + load ~80-120 horas

**Impacto**: Baixo
- Dados recentes 2022-2024 já disponíveis (5,3 M registros)
- Análise temporal limitada mas período atual coberto

**Prioridade**: Backlog

#### 3. PNI 2023/2024 via RNDS API ⚠️ API INSTÁVEL

**Status**: API retornando erro 502 frequentemente

**PNI 2023**:
- Carregados: 24 de 27 UFs
- Faltam: PE, PI, TO

**PNI 2024**:
- Carregados: 2 de 27 UFs
- Faltam: 25 UFs

**Mitigação**: ✅ Tabela `cobertura_vacinal` já possui dados agregados
- 2023: 3.818 municípios
- 2024: 5.428 municípios

**Impacto**: Baixo
- Cobertura vacinal agregada disponível
- Detalhamento por vacina e dose disponível para maioria dos anos

**Ação**: Aguardar estabilização da API RNDS do Ministério da Saúde

### 8.2 Limitações Metodológicas

#### População 0-6 anos

**Fonte**: Estimativa baseada em proporção IBGE

**Fator**: 0,00929 (9,29 crianças por 1.000 habitantes)

**Limitação**:
- Variação regional não capturada
- Municípios com alta natalidade podem ter proporção maior
- Municípios com êxodo rural podem ter proporção menor

**Impacto**:
- Cálculo de taxas per capita pode ter erro de ±15% em municípios extremos
- Nacional e grandes cidades: erro < 5%

#### Raça/Cor

**Completude por Fonte**:
- SINASC: 89,2%
- SIM: 81,4%
- SIH: 76,8%
- Disque 100: 71,3%

**Limitação**:
- Autodeclaração (mãe declara para filho no SINASC)
- Heteroclassificação em alguns sistemas (profissional de saúde)
- Campo não obrigatório em várias bases

**Impacto**:
- Análise por raça/cor limitada
- Viés de subnotificação para raças não-brancas
- Indicadores podem subestimar desigualdades raciais

#### Inter-municipalidade

**Problema**: Pessoa reside em um município mas usa serviço em outro

**Afetados**:
- **Cobertura Vacinal**: Pode ultrapassar 100% em municípios-polo
  - São Paulo: 187% (atrai de cidades vizinhas)
  - Brasília: 214% (centraliza vacinação do DF)
- **Internações**: Hospitais de referência recebem de toda região
- **Educação**: Escolas em fronteira entre municípios

**Solução Adotada**:
- Cobertura vacinal: Filtro 1-150% para remover outliers extremos
- TMI: Usar município de residência (não ocorrência)
- Educação: Dados já agregados por município da escola

#### Atualização dos Dados

**Defasagem por Fonte**:

| Fonte | Último Ano | Defasagem |
|-------|------------|-----------|
| SINASC | 2024 | 0-6 meses |
| SIM | 2024 | 0-6 meses |
| SIH | 2024 | 0-3 meses |
| PNI | 2024 | 0-2 meses |
| Censo Escolar | 2023 | 12-18 meses |
| SISVAN | 2023 | 12-18 meses |
| NBF | 2024 | 0-1 mês |
| BPC | 2024 | 0-1 mês |
| Disque 100 | 2025 S1 | 0-1 mês |
| VIVA | 2025 | 0-3 meses |

**Limitação**: Censo Escolar publicado com 1 ano de atraso

---

## 9. Metodologia de Cálculo

### 9.1 Indicadores de Saúde

#### Taxa de Mortalidade Infantil (TMI)

**Definição**: Óbitos de menores de 1 ano por mil nascidos vivos

**Fórmula**:
```
TMI = (Óbitos < 1 ano / Nascidos vivos) × 1.000
```

**Fonte de Dados**:
- Numerador: `saude.obito_infantil` WHERE `idade_meses = 0`
- Denominador: `saude.nascido_vivo`

**Agregação Temporal**:
- Nacional/Estadual: Anual
- Municipal: Trienal (últimos 3 anos) para estabilizar flutuações

**Filtros Aplicados**:
- Município de residência (não ocorrência)
- Excluir registros com município NULL

**Código**:
```sql
-- TMI Municipal (últimos 3 anos)
SELECT
    ROUND(
        COUNT(DISTINCT ob.id) * 1000.0 /
        NULLIF(COUNT(DISTINCT nv.id), 0),
        2
    ) as tmi_por_mil
FROM saude.obito_infantil ob
LEFT JOIN saude.nascido_vivo nv
    ON ob.ano = nv.ano
    AND ob.cod_municipio_res = nv.cod_municipio_nasc
WHERE ob.cod_municipio_res = '355030'  -- São Paulo
  AND ob.ano BETWEEN 2022 AND 2024
```

#### Cobertura Vacinal

**Definição**: Proporção da população-alvo que recebeu a vacina

**Fórmula CORRIGIDA** (Bug #2):
```
Cobertura = (Σ doses aplicadas / Σ população alvo) × 100
```

**ANTES (ERRADO)**:
```sql
AVG(cobertura_pct)  -- Média simples = 33,1%
```

**AGORA (CORRETO)**:
```sql
SUM(doses_aplicadas) * 100.0 / SUM(populacao_alvo)  -- Média ponderada = 26,2%
```

**Razão da Mudança**:
- Média simples dá peso igual para todos municípios
- São Paulo (11 M hab) tinha mesmo peso que Borá (836 hab)
- Média ponderada reflete corretamente a realidade nacional

**Filtros Aplicados**:
- Cobertura entre 1% e 150% (remove outliers extremos)
- Vacina específica (ex: cod_vacina = '021' para SCR)
- Ano de referência (geralmente mais recente)

**Código**:
```sql
-- Cobertura nacional SCR 2019
SELECT
    ROUND(
        SUM(doses_aplicadas) * 100.0 /
        NULLIF(SUM(populacao_alvo), 0),
        1
    ) as cobertura_pct
FROM saude.cobertura_vacinal
WHERE cod_vacina = '021'
  AND ano = 2019
  AND cobertura_pct BETWEEN 1 AND 150
```

### 9.2 Indicadores de Educação

#### Taxa de Atendimento Creche

**Definição**: Proporção de crianças 0-3 anos matriculadas em creche

**Fórmula**:
```
Taxa = (Matrículas creche / População 0-3) × 100
```

**Estimativa População 0-3**:
```
Pop 0-3 = Pop 0-6 × (4/7)
```

**Justificativa**:
- Faixa 0-6 anos = 7 anos
- Faixa 0-3 anos = 4 anos
- Proporção: 4/7 ≈ 57,1%

**Fonte de Dados**:
- Numerador: `educacao.censo_escolar_municipio_ano.total_matriculas_creche`
- Denominador: `geo.municipio.populacao_0a6_2022 * 4/7`

**Código CORRIGIDO** (Bug #3):
```sql
-- ANTES (ERRADO): Soma parcial + integral + maternal = duplicação
SELECT
    SUM(matriculas_creche_parcial) +
    SUM(matriculas_creche_integral) +
    SUM(matriculas_maternal)  -- ERRO: maternal já incluído no total
FROM educacao.censo_escolar_municipio_ano
WHERE ano = 2022
-- Resultado ERRADO: 8.042.534

-- AGORA (CORRETO): Usar campo agregado
SELECT
    SUM(total_matriculas_creche)::bigint as matriculas_creche
FROM educacao.censo_escolar_municipio_ano
WHERE ano = 2022
-- Resultado CORRETO: 3.935.689
```

**Meta PNE**: 50% até 2024

#### Gap de Cobertura

**Definição**: Quantidade de crianças 0-3 anos sem vaga em creche

**Fórmula**:
```
Gap = População 0-3 estimada - Matrículas creche
```

**Código**:
```sql
SELECT
    ROUND(SUM(m.populacao_0a6_2022 * 4.0 / 7))::bigint as pop_0a3_estimada,
    (SELECT SUM(total_matriculas_creche)::bigint
     FROM educacao.censo_escolar_municipio_ano
     WHERE ano = 2022) as matriculas_2022,
    ROUND(SUM(m.populacao_0a6_2022 * 4.0 / 7))::bigint -
    (SELECT SUM(total_matriculas_creche)::bigint
     FROM educacao.censo_escolar_municipio_ano
     WHERE ano = 2022) as gap_criancas
FROM geo.municipio m
```

**Resultado 2022**:
- População 0-3: 6.737.000
- Matrículas: 3.935.689
- **Gap: 2.801.311** crianças sem vaga

### 9.3 Indicadores de Nutrição

#### Prevalência de Stunting (Desnutrição Crônica)

**Definição**: Percentual de crianças com baixa estatura para a idade

**Classificação OMS**:
- "baixa estatura para a idade"
- "muito baixa estatura para a idade"

**Fórmula**:
```
% Stunting = (Crianças com stunting / Total avaliadas) × 100
```

**Fonte**:
- SISVAN Microdados: `nutricao.sisvan_crianca.altura_x_idade`
- SISVAN API: `nutricao.sisvan_municipio_ano.pct_stunting`

**Código** (agregação municipal):
```sql
SELECT
    cod_municipio,
    ano,
    COUNT(*) as total_avaliacoes,
    SUM(CASE WHEN altura_x_idade IN (
        'baixa estatura para a idade',
        'muito baixa estatura para a idade'
    ) THEN 1 ELSE 0 END) as qtd_stunting,
    ROUND(
        SUM(CASE WHEN altura_x_idade IN (
            'baixa estatura para a idade',
            'muito baixa estatura para a idade'
        ) THEN 1 ELSE 0 END) * 100.0 /
        NULLIF(COUNT(*), 0),
        2
    ) as pct_stunting
FROM nutricao.sisvan_crianca
WHERE ano = 2023
  AND fase_vida_codigo IN (2, 3)  -- 6m-2a e 2-5a
GROUP BY cod_municipio, ano
```

### 9.4 Indicadores de Violência

#### Taxa de Violência por 10 mil crianças

**Definição**: Notificações de violência por 10 mil crianças 0-6 anos

**Fórmula**:
```
Taxa = (Total notificações / População 0-6) × 10.000
```

**Fonte de Dados**:
- Numerador: `violencia.notificacao_viva` ou `violencia.disque100`
- Denominador: `geo.municipio.populacao_0a6_2022`

**Agregação Temporal**: Trienal (últimos 3 anos) para estabilizar

**Código CORRIGIDO** (Bug #4 - formatação):
```sql
-- Taxa com formatação correta para percentuais pequenos
SELECT
    m.cod_ibge_6,
    m.nome,
    COUNT(v.id) as total_notificacoes,
    ROUND(
        COUNT(v.id) * 10000.0 /
        NULLIF(m.populacao_0a6_2022, 0),
        CASE
            WHEN (COUNT(v.id) * 10000.0 / m.populacao_0a6_2022) < 10
            THEN 3  -- 3 decimais para taxas < 10
            ELSE 1  -- 1 decimal para >= 10
        END
    ) as taxa_por_10mil
FROM geo.municipio m
LEFT JOIN violencia.notificacao_viva v
    ON m.cod_ibge_6 = v.cod_municipio
WHERE v.ano BETWEEN 2022 AND 2024
  AND v.faixa_etaria <= 6
GROUP BY m.cod_ibge_6, m.nome, m.populacao_0a6_2022
```

**Exemplo CORRIGIDO**:
- Porto Barreiro-PR: 13 notificações em 14.482 crianças
- Taxa = (13 / 14.482) × 10.000 = **8,977 por 10 mil**
- ANTES: mostrava "0%" (Bug #4)
- AGORA: mostra "8,98 por 10 mil" corretamente

### 9.5 Índice Composto de Primeira Infância

**Definição**: Índice sintético 0-100 combinando 4 dimensões

**Dimensões** (peso igual 25% cada):
1. **Educação**: Taxa de atendimento creche
2. **Saúde**: Cobertura vacinal média
3. **Nutrição**: Inverso da desnutrição (100 - % stunting)
4. **Proteção**: Inverso da violência normalizado

**Fórmula**:
```
Índice = (Educação + Saúde + Nutrição + Proteção) / 4
```

Onde:
- Educação = % cobertura creche (0-100)
- Saúde = % cobertura vacinal média (0-100)
- Nutrição = 100 - % stunting (0-100)
- Proteção = 100 - MIN(taxa_violencia/100, 100) (0-100)

**Código**:
```sql
SELECT
    ROUND((
        COALESCE(edu.taxa_creche, 0) +
        COALESCE(sau.cobertura_vac, 0) +
        (100 - COALESCE(nut.pct_stunting, 0)) +
        (100 - LEAST(COALESCE(vio.taxa_10mil, 0) / 100, 100))
    ) / 4, 2) as indice_primeira_infancia
FROM geo.municipio m
LEFT JOIN ... -- joins das 4 dimensões
WHERE m.cod_ibge_6 = $1
```

**Interpretação**:
- 80-100: Excelente
- 60-80: Bom
- 40-60: Regular
- 20-40: Ruim
- 0-20: Crítico

---

## 10. Referências e Fontes Oficiais

### 10.1 Sistemas de Informação

| Sistema | Órgão | URL | Frequência |
|---------|-------|-----|------------|
| SINASC | MS/DATASUS | https://datasus.saude.gov.br/ | Mensal |
| SIM | MS/DATASUS | https://datasus.saude.gov.br/ | Mensal |
| SIH | MS/DATASUS | https://datasus.saude.gov.br/ | Mensal |
| PNI | MS/PNI | https://datasus.saude.gov.br/ | Mensal |
| SISVAN | MS/DAB | https://sisaps.saude.gov.br/sisvan/ | Mensal |
| Censo Escolar | MEC/INEP | https://www.gov.br/inep/censo-escolar | Anual |
| NBF | MDS | https://portaldatransparencia.gov.br/ | Mensal |
| BPC | MDS | https://portaldatransparencia.gov.br/ | Mensal |
| Disque 100 | MDH | https://www.gov.br/mdh/disque-100 | Semestral |
| VIVA | MS/SINAN | https://datasus.saude.gov.br/ | Mensal |

### 10.2 Metodologias de Referência

- **OMS**: Padrões de crescimento infantil (2006)
- **IBGE**: Estimativas populacionais intercensitárias
- **INEP**: Metodologia Censo Escolar
- **PNE**: Plano Nacional de Educação (Lei 13.005/2014)
- **ECA**: Estatuto da Criança e do Adolescente (Lei 8.069/1990)
- **PNAISC**: Política Nacional de Atenção Integral à Saúde da Criança

---

**Documento gerado em**: 2026-06-01
**Versão**: 1.0
**Responsável**: Observatório da Primeira Infância / INSPIRE Meta 5
**Contato**: CPQD / Campinas-SP
