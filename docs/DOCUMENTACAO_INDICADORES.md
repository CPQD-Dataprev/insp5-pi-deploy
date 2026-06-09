# Documentação de Indicadores, Cálculos e Dados
**Observatório de Dados da Primeira Infância (PI)**
**Versão:** 1.0 — Maio de 2026

> Este documento descreve **exclusivamente os dados**: de onde vêm, como são calculados, quais filtros são aplicados e como se chegou em cada indicador exibido na plataforma. Cada número que o usuário vê na interface tem sua fórmula e origem detalhadas aqui.

---

## Sumário

1. [Visão Geral do Fluxo de Dados](#1-visão-geral-do-fluxo-de-dados)
2. [Fontes de Dados e Cobertura](#2-fontes-de-dados-e-cobertura)
3. [Hierarquia Geográfica e Codificações](#3-hierarquia-geográfica-e-codificações)
4. [Eixo Saúde — Indicadores e Fórmulas](#4-eixo-saúde--indicadores-e-fórmulas)
5. [Eixo Educação — Indicadores e Fórmulas](#5-eixo-educação--indicadores-e-fórmulas)
6. [Eixo Dignidade — Indicadores e Fórmulas](#6-eixo-dignidade--indicadores-e-fórmulas)
7. [Eixo Violência — Indicadores e Fórmulas](#7-eixo-violência--indicadores-e-fórmulas)
8. [Indicadores Nacionais e Painel Inicial](#8-indicadores-nacionais-e-painel-inicial)
9. [Indicadores SDG / UNICEF / PNE](#9-indicadores-sdg--unicef--pne)
10. [Indicadores Nutricionais (SISVAN)](#10-indicadores-nutricionais-sisvan)
11. [Comparativos Município × Estado × Brasil](#11-comparativos-município--estado--brasil)
12. [Análises Intersetoriais](#12-análises-intersetoriais)
13. [Tabela Consolidada de Indicadores](#13-tabela-consolidada-de-indicadores)
14. [Limitações e Notas Metodológicas](#14-limitações-e-notas-metodológicas)

---

## 1. Visão Geral do Fluxo de Dados

```mermaid
flowchart TD
    subgraph FONTES["Fontes Primárias"]
        F1[DATASUS\nSINASC · SIH · SIM]
        F2[DEMAS API\nPNI · Previne Brasil]
        F3[IBGE\nCenso 2022 · MUNIC]
        F4[Portal Transparência\nNBF · BPC]
        F5[INEP/MEC\nCenso Escolar · IDEB]
        F6[SISVAN\nEstado Nutricional]
        F7[Ministério dos Direitos\nDisque 100 · SINAN]
        F8[SUAS\nCRAS · CREAS]
    end

    subgraph ETL["Pipeline ETL (Python)"]
        E1[load_sinasc.py]
        E2[load_pni_api.py]
        E3[load_bpc_gaps.py]
        E4[load_sisvan_municipio.py]
        E5[load_ideb.py]
        E6[load_arboviroses_api.py]
        E7[load_disque100.py]
        E8[load_cadunico_suas.py]
        E9[load_vacina_zip.py]
    end

    subgraph DB["PostgreSQL 17 — 8 schemas"]
        S1[(saude)]
        S2[(educacao)]
        S3[(nutricao)]
        S4[(violencia)]
        S5[(protecao_social)]
        S6[(demografia)]
        S7[(geo)]
        S8[(dim)]
    end

    subgraph VIEWS["Views Materializadas"]
        V1[indicadores.sdg_municipio_ano]
        V2[indicadores.ranking_municipios]
        V3[indicadores.resumo_municipio]
    end

    subgraph API["API Routes (Next.js)"]
        A1[/api/indicadores?tipo=saude]
        A2[/api/indicadores?tipo=educacao]
        A3[/api/indicadores?tipo=dignidade]
        A4[/api/nacional]
        A5[/api/estados]
    end

    F1 --> E1
    F2 --> E2
    F4 --> E3
    F6 --> E4
    F5 --> E5
    F7 --> E7
    F8 --> E8
    F2 --> E9

    E1 --> S1
    E2 --> S1
    E3 --> S5
    E4 --> S3
    E5 --> S2
    E7 --> S4
    E8 --> S5
    E9 --> S1

    S1 & S2 & S3 & S4 & S5 & S6 --> V1
    V1 --> V2 & V3

    DB --> A1 & A2 & A3 & A4 & A5
```

---

## 2. Fontes de Dados e Cobertura

```mermaid
timeline
    title Cobertura Temporal por Fonte
    section SINASC (Nascidos Vivos)
        2012 : Início histórico
        2022 : 2,6M registros
        2023 : 2,5M registros (mais recente)
    section SIH (Internações)
        2019 : Início carregado
        2022 : 1,2M internações pediátricas
        2023 : Disponível (processando)
    section SIM (Óbitos)
        2019 : Início
        2022 : ~500k óbitos totais
        2023 : Parcial
    section PNI (Vacinação)
        1994 : Início histórico
        2019 : Última via DBF/DATASUS
        2022 : Via Vacina.zip (190k registros)
        2024 : Via DEMAS API (aguardando)
    section NBF / BPC
        2020 : Início BPC
        2023 : 5.470 municípios
        2024 : Em carregamento
    section SISVAN
        2022 : 13,5M avaliações
        2023 : Disponível
    section Censo Escolar
        2019 : Histórico
        2022 : 300k escolas
        2024 : Em processamento
    section Disque 100
        2024 : Início
        2025 : Semestre 1 disponível
```

### Tabela de Fontes

| Sigla | Nome Completo | Órgão | Granularidade | Formato de Ingestão |
|-------|--------------|-------|---------------|---------------------|
| **SINASC** | Sistema de Informação sobre Nascidos Vivos | DATASUS/MS | Registro individual | CSV/ZIP |
| **SIH** | Sistema de Informações Hospitalares | DATASUS/MS | AIH individual | DBC (comprimido) |
| **SIM** | Sistema de Informações sobre Mortalidade | DATASUS/MS | Declaração de Óbito | DBC |
| **PNI** | Programa Nacional de Imunizações | CGPNI/MS | Por município/vacina/ano | DBF + API REST |
| **SISVAN** | Sist. Vigilância Alimentar e Nutricional | DAB/MS | Registro individual | CSV / API |
| **Previne Brasil** | Indicadores APS | CONASEMS | Por município/indicador | API REST (SISAB) |
| **NBF** | Novo Bolsa Família | Portal Transparência | Por município/mês | API REST |
| **BPC** | Benefício de Prestação Continuada | Portal Transparência | Por município/mês | API REST |
| **CRAS/CREAS** | Centros de Ref. Assistência Social | SUAS/MDS | Por município/mês | API MDS |
| **Censo Escolar** | Censo da Educação Básica | INEP/MEC | Por escola/turma | CSV/ZIP |
| **IDEB** | Índice Desenv. Educ. Básica | INEP/MEC | Por escola/município | XLS |
| **SINAN VIVA** | Vigilância de Violências e Acidentes | CGDANT/SVS | Notificação individual | DBC |
| **Disque 100** | Canal Denúncias Violência | MDH | Por denúncia | API REST |
| **MUNIC** | Pesquisa de Informações Básicas Municipais | IBGE | Por município | API |
| **Censo 2022** | Censo Demográfico 2022 | IBGE | Por município/setor | Agregados |

---

## 3. Hierarquia Geográfica e Codificações

### Hierarquia

```mermaid
graph TD
    BR[Brasil\n1 unidade]
    BR --> N[Norte\n7 estados]
    BR --> NE[Nordeste\n9 estados]
    BR --> CO[Centro-Oeste\n4 estados]
    BR --> SE[Sudeste\n4 estados]
    BR --> S[Sul\n3 estados]

    N --> AM[Amazonas]
    NE --> BA[Bahia]
    SE --> SP[São Paulo\n645 municípios]
    S --> RS[Rio Grande do Sul]

    SP --> MUN["5.570 Municípios\n(total Brasil)"]
    MUN --> MIC[Microrregião]
    MIC --> MES[Mesorregião]
```

### Codificação de Municípios

| Sistema | Dígitos | Exemplo | Observação |
|---------|---------|---------|------------|
| **IBGE 6 dígitos** | 6 | `355030` | Padrão interno do sistema |
| **IBGE 7 dígitos** | 7 | `3550308` | Com dígito verificador (Censo) |
| **DATASUS** | 6 | `355030` | Igual ao IBGE 6 dígitos |

> **Regra:** Todo código de município é normalizado para **6 dígitos** na ingestão ETL. Código de 7 dígitos tem o último algarismo removido (`cod[:6]`). Códigos com `.` decimal (vindos de float) têm a parte fracionária descartada.

### Codificações Importantes (Dimensões)

```mermaid
classDiagram
    class RacaCor {
        1: Branca
        2: Preta
        3: Amarela
        4: Parda
        5: Indígena
        9: Ignorada
    }

    class ConsultasPrenatal_SINASC {
        1: Nenhuma
        2: 1 a 3 consultas
        3: 4 a 6 consultas
        4: 7 ou mais ← ADEQUADO
        9: Ignorado ← EXCLUÍDO do cálculo
    }

    class TipoParto_SINASC {
        1: Vaginal
        2: Cesariana
        9: Ignorado
    }

    class FaseVida_SISVAN {
        1: Menor de 6 meses
        2: 6 meses a 2 anos
        3: 2 a 5 anos
    }

    class IdadeInternacao_SIH {
        COD_IDADE_2: Dias de vida
        COD_IDADE_3: Meses de vida
        COD_IDADE_4: Anos ← IDADE <= 6
    }
```

---

## 4. Eixo Saúde — Indicadores e Fórmulas

### 4.1 Fluxo de Dados do Eixo Saúde

```mermaid
flowchart LR
    subgraph Fontes
        S1[SINASC\nNascidos Vivos]
        S2[SIM\nÓbitos]
        S3[SIH\nInternações]
        S4[PNI\nVacinação]
        S5[SISAB\nPrevine Brasil]
    end

    subgraph Tabelas
        T1[saude.nascido_vivo\n~7,5M registros]
        T2[saude.obito_infantil_municipio_ano\npré-calculado]
        T3[saude.internacao\n~1M pediatria]
        T4[saude.cobertura_vacinal\n190k+ registros]
        T5[saude.previne_brasil]
    end

    subgraph Indicadores
        I1[% Pré-natal Adequado]
        I2[Taxa Mortalidade Infantil]
        I3[% Prematuridade]
        I4[% Baixo Peso ao Nascer]
        I5[Internações por CID]
        I6[Cobertura Vacinal]
        I7[Vacinas em Dia\nPrevine Brasil]
    end

    S1 --> T1 --> I1 & I3 & I4
    S2 --> T2 --> I2
    S3 --> T3 --> I5
    S4 --> T4 --> I6
    S5 --> T5 --> I7
```

### 4.2 Nascidos Vivos (SINASC)

**Tabela:** `saude.nascido_vivo`
**Granularidade:** Registro individual por nascimento

```mermaid
flowchart TD
    RAW[Arquivo CSV SINASC\nDATASUS]
    RAW --> VAL{Validações ETL}
    VAL -->|semanas_gestacao 20-45| V1[✓ Gestação válida]
    VAL -->|peso_gramas 200-9000| V2[✓ Peso válido]
    VAL -->|cod_municipio_res válido| V3[✓ Município válido]
    V1 & V2 & V3 --> DB[(saude.nascido_vivo)]
    DB --> Q1["Total NV = COUNT(*)"]
    DB --> Q2["% Pré-natal Adequado\n= COUNT FILTER consultas=4\n  / COUNT FILTER consultas≠9\n  × 100"]
    DB --> Q3["% Prematuridade\n= COUNT FILTER semanas<37\n  / COUNT(*) × 100"]
    DB --> Q4["% Baixo Peso\n= COUNT FILTER peso<2500g\n  / COUNT(*) × 100"]
    DB --> Q5["% Cesariana\n= COUNT FILTER tipo_parto=2\n  / COUNT FILTER tipo_parto≠9\n  × 100"]
```

#### Fórmulas SINASC

| Indicador | Fórmula SQL | Filtro Principal | Observação |
|-----------|-------------|------------------|------------|
| **Total NV** | `COUNT(*)` | `ano = 2023` | Por município de residência |
| **% Pré-natal Adequado** | `COUNT(*) FILTER (WHERE consultas_prenatal=4) * 100.0 / COUNT(*) FILTER (WHERE consultas_prenatal <> 9)` | `ano = 2023` | Código `4` = "7 ou mais consultas"; código `9` excluído por ser "ignorado" |
| **% Prematuridade** | `COUNT(*) FILTER (WHERE semanas_gestacao < 37) * 100.0 / COUNT(*)` | `ano = 2023` | < 37 semanas = prematuro (OMS) |
| **% Muito Prematuro** | `COUNT(*) FILTER (WHERE semanas_gestacao < 32) * 100.0 / COUNT(*)` | `ano = 2023` | < 32 semanas = muito prematuro |
| **% Baixo Peso** | `COUNT(*) FILTER (WHERE peso_gramas < 2500) * 100.0 / COUNT(*)` | `ano = 2023` | < 2.500g = baixo peso ao nascer (OMS) |
| **% Cesariana** | `COUNT(*) FILTER (WHERE tipo_parto = 2) * 100.0 / COUNT(*) FILTER (WHERE tipo_parto <> 9)` | `ano = 2023` | Tipo `2` = cesariana; `9` excluído |
| **Mãe adolescente (<18)** | `COUNT(*) FILTER (WHERE idade_mae < 18) * 100.0 / COUNT(*)` | `ano = 2023` | Indicador de vulnerabilidade |

### 4.3 Mortalidade Infantil (SIM)

**Tabela:** `saude.obito_infantil_municipio_ano` (pré-calculada no ETL)

```mermaid
flowchart LR
    SIM[SIM — Declaração\nde Óbito] --> ETL[load_sim.py]
    SINASC2[SINASC\nNascidos Vivos\ndo mesmo ano] --> ETL
    ETL -->|"Taxa = Óbitos_0a4 / NV × 1.000"| TMI[Taxa Mortalidade\nInfantil por 1.000 NV]
    ETL -->|"Neonatal precoce = 0-6 dias"| TNN[Taxa Mortalidade\nNeonatal por 1.000 NV]
    ETL -->|"Fetal = óbito intraútero\n≥22 semanas"| TF[Taxa Mortalidade\nFetal]
    TMI & TNN & TF --> DB2[(saude.obito_infantil\n_municipio_ano)]
```

#### Fórmulas de Mortalidade

| Indicador | Fórmula | Denominador | Meta |
|-----------|---------|-------------|------|
| **Taxa de Mortalidade Infantil (TMI)** | `(Óbitos 0-11 meses / NV) × 1.000` | Nascidos Vivos do mesmo ano/município | OMS: < 10/1.000 |
| **Taxa Mortalidade Neonatal Precoce** | `(Óbitos 0-6 dias / NV) × 1.000` | NV | — |
| **Taxa Mortalidade Neonatal Tardia** | `(Óbitos 7-27 dias / NV) × 1.000` | NV | — |
| **Taxa Mortalidade Neonatal Total** | `(Óbitos 0-27 dias / NV) × 1.000` | NV | SDG 3.2.2 |
| **Taxa Mortalidade Pós-neonatal** | `(Óbitos 28 dias-11 meses / NV) × 1.000` | NV | — |
| **Taxa Mortalidade <5 anos** | `(Óbitos 0-4 anos / NV) × 1.000` | NV | SDG 3.2.1 |

### 4.4 Internações Pediátricas (SIH)

**Tabela:** `saude.internacao`
**Filtro de Idade:**

```mermaid
flowchart TD
    AIH[AIH — Autorização\nInternação Hospitalar] --> FILTRO{Filtro Idade}
    FILTRO -->|COD_IDADE=4 E IDADE ≤ 6| OK1[Criança 0-6 anos]
    FILTRO -->|COD_IDADE=2 meses| OK2[Bebê meses]
    FILTRO -->|COD_IDADE=3 dias| OK3[Neonato dias]
    FILTRO -->|outros| DESCARTA[Descartado]
    OK1 & OK2 & OK3 --> DB3[(saude.internacao)]
    DB3 --> CID[Extrai Capítulo CID-10\n= 1ª letra do diagnóstico]
    CID --> AGR[Agrupa por\ncapítulo/município/ano]
```

#### Capítulos CID-10 Monitorados

| Capítulo | Descrição | Exemplo |
|----------|-----------|---------|
| **A** | Doenças infecciosas e parasitárias | Diarreia, cólera |
| **B** | Doenças virais | Hepatite viral, dengue |
| **J** | Doenças do aparelho respiratório | Pneumonia, bronquiolite |
| **K** | Doenças do aparelho digestivo | Gastroenterite |
| **P** | Afecções período perinatal | Asfixia, prematuridade |

### 4.5 Cobertura Vacinal (PNI)

**Tabela:** `saude.cobertura_vacinal`

```mermaid
flowchart TD
    DBF[DBF via DATASUS\n1994-2019] --> VAC1[load_vacina_zip.py\n+ load_pni_api.py]
    ZIP[Vacina.zip\n2020-2022] --> VAC1
    API[DEMAS API\n2023-2024 em aguardo] --> VAC2[load_pni_api.py]
    VAC1 & VAC2 --> TB[(saude.cobertura_vacinal)]
    TB --> COB["Cobertura (%) =\ndoses_aplicadas / populacao_alvo × 100"]
    COB --> FILTRO{Filtro Outliers}
    FILTRO -->|"1% ≤ cobertura ≤ 150%"| VALIDO[Valor exibido]
    FILTRO -->|"> 150% ou < 1%"| EXCLUIDO[Excluído como erro de dados]
```

#### Vacinas e Códigos PNI

| Código | Vacina | Faixa Alvo | Meta |
|--------|--------|-----------|------|
| **021** | Tríplice Viral (1ª dose) | 12 meses | 95% |
| **021** | Tríplice Viral (2ª dose) | 15 meses | 95% |
| **072** | BCG | Ao nascer | 90% |
| **099** | Hepatite B | Ao nascer + 2/4/6m | 95% |
| **080** | Pentavalente | 2, 4 e 6 meses | 95% |
| **012** | Pneumocócica 10V | 2, 4, 12 meses | 95% |
| **061** | Rotavírus Oral | 2 e 4 meses | 90% |
| **074** | Poliomielite (Oral) | 2, 4, 6m + reforços | 95% |
| **074** | Poliomielite (Inativada) | 4 meses | 95% |
| **053** | Meningocócica C | 3, 5, 12 meses | 95% |
| **006** | Febre Amarela | 9 meses | 95% |
| **096** | Hepatite A | 15 meses | 95% |
| **DTP** | DTP (reforço) | 15 meses e 4 anos | 95% |
| **VAR** | Varicela | 15 meses | 95% |

> **Cálculo de Cobertura:** `doses_aplicadas / populacao_alvo × 100`
> **Outlier:** Valores > 150% indicam erro no denominador (população subestimada) e são **excluídos** dos indicadores nacionais/estaduais.

### 4.6 Previne Brasil (SISAB)

**Tabela:** `saude.previne_brasil`

| cod_indicador | Nome | Fórmula | Meta |
|---------------|------|---------|------|
| **10** | Pré-natal (6+ consultas, início no 1º trimestre) | `n_gestantes_adequadas / total_gestantes × 100` | ≥ 60% |
| **40** | Vacinas em dia (Criança) | `n_criancas_vacinadas / total_criancas_acomp × 100` | ≥ 70% |
| **50** | Monitoramento Crescimento/Desenvolvimento | `n_criancas_monit / total_criancas_acomp × 100` | ≥ 60% |

---

## 5. Eixo Educação — Indicadores e Fórmulas

### 5.1 Fluxo Educação

```mermaid
flowchart LR
    subgraph Fontes_Edu
        CE[Censo Escolar\nINEP]
        PNAD[PNAD Contínua\nIBGE]
        IDEB[IDEB\nINEP]
    end

    subgraph ETL_Edu
        L1[load_censo_escolar.py]
        L2[load_ideb.py\n127.627 registros]
    end

    subgraph Tabelas_Edu
        T1[educacao.escola\n~300k escolas]
        T2[educacao.frequencia_creche\ncobertura por faixa etária]
        T3[educacao.ideb_municipio\n5.570 × 10 edições]
    end

    subgraph Ind_Edu
        I1["Cobertura Creche\n(0-3 anos) %"]
        I2["Cobertura Pré-escola\n(4-5 anos) %"]
        I3["Gap Matrículas"]
        I4[IDEB por fase]
    end

    CE --> L1 --> T1 & T2 --> I1 & I2 & I3
    IDEB --> L2 --> T3 --> I4
```

### 5.2 Fórmulas de Cobertura Escolar

```mermaid
flowchart TD
    POP["Censo 2022\npopulacao_0a6_2022\n(geo.municipio)"] --> ESTIM

    ESTIM["Estimar Pop 0-3\n= populacao_0a6 × 4/7\n\nRacional: população\n0-6 anos inclui 7 coortes\nanuais; 4 delas são 0-3"] --> GAP

    MAT["Matrículas Creche\n(frequencia_creche WHERE\nfaixa='0_3' AND frequenta=true)"] --> COB & GAP

    COB["Cobertura (%) =\nmatrículas_creche / pop_0a3 × 100\n\nFonte: proporcao_pct\nna tabela"] --> EXIBE[Exibido na plataforma]

    GAP["Gap Matrículas =\npop_0a3 - matrículas_creche\n\nRepresenta crianças sem acesso\nà educação infantil"] --> EXIBE
```

#### Fórmulas Educação

| Indicador | Fórmula | Filtro | Fonte | Ano |
|-----------|---------|--------|-------|-----|
| **Cobertura Creche (0-3)** | `proporcao_pct` (pré-calculado) | `faixa_etaria='0_3', frequenta=true` | Censo Escolar + PNAD | 2022 |
| **Cobertura Pré-escola (4-5)** | `proporcao_pct` | `faixa_etaria='4_5', frequenta=true` | Censo Escolar + PNAD | 2022 |
| **Matrículas Creche** | `SUM(total)` | `faixa='0_3', tipo_escola='creche'` | Censo Escolar | 2022 |
| **Pop Estimada 0-3** | `ROUND(populacao_0a6_2022 × 4.0/7)` | por município | Censo 2022 | 2022 |
| **Gap Matrículas Creche** | `pop_0a3_estimada - matriculas_creche` | por município | Composite | 2022 |
| **Escolas com Creche** | `total_escolas_creche` | por município | Censo Escolar | 2022 |
| **IDEB 4º ano** | Diretamente do INEP | `fase='fundamental_anos_iniciais'` | INEP | 2005-2023 |
| **Meta IDEB atingida** | `nota_observada >= meta_projetada` | por município/fase | INEP | por edição |

> **Nota Metodológica:** A proporção `4/7` para estimar a população 0-3 a partir da 0-6 pressupõe distribuição uniforme de nascimentos entre os anos. É uma aproximação; dados do Registro Civil fornecem a contagem exata, mas nem sempre estão disponíveis no nível municipal para todos os anos.

### 5.3 Série Temporal Educação (3 Níveis)

```sql
-- Exemplo de query para cobertura creche — município, estado e Brasil
SELECT fc.ano,
    MAX(CASE WHEN fc.cod_municipio = $1 THEN fc.proporcao_pct END)   AS municipio,
    ROUND(AVG(CASE WHEN m.uf_sigla = (
        SELECT uf_sigla FROM geo.municipio WHERE cod_ibge_6 = $1
    ) THEN fc.proporcao_pct END), 1)                                  AS estado,
    ROUND(AVG(fc.proporcao_pct), 1)                                   AS brasil
FROM educacao.frequencia_creche fc
JOIN geo.municipio m ON m.cod_ibge_6 = fc.cod_municipio
WHERE fc.faixa_etaria = '0_3'
GROUP BY fc.ano
ORDER BY fc.ano
```

---

## 6. Eixo Dignidade — Indicadores e Fórmulas

### 6.1 Fluxo Dignidade

```mermaid
flowchart LR
    subgraph Fontes_Dig
        PT[Portal Transparência\nAPI]
        SUAS[SUAS / MDS\nRMA]
        IBGE2[IBGE\nMUNIC 2023]
    end

    subgraph Tabelas_Dig
        T1[protecao_social\n.beneficios_municipio_ano]
        T2[protecao_social\n.suas_municipio_ano]
        T3[protecao_social\n.munic_primeira_infancia]
    end

    subgraph Indicadores_Dig
        I1[NBF — Novo Bolsa Família]
        I2[BPC — Prestação Continuada]
        I3[CRAS — Atendimentos]
        I4[Políticas Municipais\n8 indicadores booleanos]
    end

    PT --> T1 --> I1 & I2
    SUAS --> T2 --> I3
    IBGE2 --> T3 --> I4
```

### 6.2 Benefícios Sociais (NBF e BPC)

```mermaid
flowchart TD
    API_PT["Portal Transparência API\n/bpc-por-municipio\n/novo-bolsa-familia-por-municipio"]
    API_PT --> COLETA["Coleta por município × mês\nanos: 2020-2024"]
    COLETA --> AGR["Agrupa por ano\n= quantidade no mês de dezembro\n(representativo do ano)"]
    AGR --> TB[(beneficios_municipio_ano)]
    TB --> NBF_IND["NBF: famílias beneficiadas\n= quantidade_dezembro WHERE programa='NBF'"]
    TB --> BPC_IND["BPC: beneficiários\n= quantidade_dezembro WHERE programa='BPC'\nFiltro: 0-6 anos (quando disponível)"]
```

> **Por que dezembro?** O mês de dezembro representa o estoque de beneficiários ao final do ano, eliminando sazonalidades de entrada e saída ao longo do ano.

#### Fórmulas Proteção Social

| Indicador | Fórmula | Fonte | Observação |
|-----------|---------|-------|------------|
| **Famílias NBF** | `quantidade_dezembro WHERE programa='NBF'` | Portal Transparência | Por município, anual |
| **Beneficiários BPC** | `quantidade_dezembro WHERE programa='BPC'` | Portal Transparência | Inclui todas as faixas etárias |
| **Atendimentos CRAS** | `SUM(total_atendimentos)` | SUAS RMA | Por município/ano |
| **Famílias c/ criança 0-6 (CRAS)** | `SUM(familias_com_crianca_0a6)` | SUAS RMA | Dado específico para PI |
| **Visitas Domiciliares CRAS** | `SUM(visitas_domiciliares)` | SUAS RMA | Indicador de busca ativa |
| **Atendimentos PAEFI (CREAS)** | `SUM(total_atendimentos_paefi)` | SUAS RMA | Proteção especial média |
| **Crianças/adolesc. vítimas** | `SUM(criancas_adolescentes_vitima)` | SUAS RMA | CREAS |

### 6.3 Políticas Municipais (MUNIC 2023)

**Fonte:** IBGE MUNIC 2023 — Pesquisa de Informações Básicas Municipais

Todos são indicadores **booleanos** (sim/não), coletados por questionário junto às prefeituras:

| Campo | Pergunta MUNIC | Positivo Significa |
|-------|---------------|-------------------|
| `tem_lei_primeira_infancia` | Município tem lei específica para PI? | Comprometimento legal |
| `tem_secretaria_crianca` | Existe secretaria dedicada à criança? | Estrutura administrativa |
| `tem_coordenacao_infancia` | Existe coordenação de infância? | Gestão focalizada |
| `tem_comite_intersetorial` | Existe comitê intersetorial? | Governança integrada |
| `tem_programa_visita_domiciliar` | Programa de visita domiciliar? | Busca ativa |
| `tem_programa_estimulacao_precoce` | Programa de estimulação precoce? | Desenvolvimento integral |
| `tem_programa_nutricao_infantil` | Programa de nutrição infantil? | Segurança alimentar |
| `tem_conselho_tutelar` | Conselho Tutelar ativo? | Proteção de direitos |

> **Score composto:** A plataforma soma os `true` para gerar um score de 0-8, permitindo ranking de municípios por comprometimento com a primeira infância.

---

## 7. Eixo Violência — Indicadores e Fórmulas

### 7.1 Fluxo Violência

```mermaid
flowchart LR
    subgraph Fontes_Viol
        SINAN[SINAN VIVA\nDATASUS]
        D100[Disque 100\nMDH API]
    end

    subgraph ETL_Viol
        LV[load_arboviroses_api.py\n+ load_sinan_viol.py]
        LD[load_disque100.py]
    end

    subgraph Tabelas_Viol
        TV1[violencia\n.notificacao_viva]
        TV2[violencia\n.violencia_municipio_ano\nagregado]
        TV3[violencia\n.disque100]
    end

    subgraph Indicadores_Viol
        IV1[Notificações Violência Física]
        IV2[Notificações Violência Sexual]
        IV3[Notificações Negligência]
        IV4[Total Notificações VIVA]
        IV5[Denúncias Disque 100\npor semestre]
    end

    SINAN --> LV --> TV1 --> TV2 --> IV1 & IV2 & IV3 & IV4
    D100 --> LD --> TV3 --> IV5
```

### 7.2 Tipos de Violência (SINAN VIVA)

```mermaid
pie title Distribuição por Tipo (referência nacional)
    "Negligência / Abandono" : 35
    "Violência Física" : 30
    "Violência Psicológica" : 15
    "Violência Sexual" : 12
    "Outras" : 8
```

#### Fórmulas Violência

| Indicador | Campo/Fórmula | Filtro | Tabela |
|-----------|---------------|--------|--------|
| **Total Notificações VIVA** | `SUM(total_notif_viva)` | por município/ano | `violencia_municipio_ano` |
| **Notif. Violência Física** | `SUM(notif_fisica)` | idem | idem |
| **Notif. Violência Sexual** | `SUM(notif_sexual)` | idem | idem |
| **Notif. Negligência** | `SUM(notif_negligencia)` | idem | idem |
| **Taxa de Notificação** | `total_notif_viva / populacao_0a6 × 10.000` | por município | composite |
| **Denúncias Disque 100** | `COUNT(*)` | por município, semestre/ano | `disque100` |

> **Importante:** As notificações do SINAN VIVA representam casos **notificados** às unidades de saúde, não o total de casos ocorridos. Estudos estimam que a subnotificação é de 10-20×. O Disque 100 capta denúncias da população geral, sendo fontes complementares.

### 7.3 Série Temporal com 3 Níveis

```sql
-- Query para série temporal de violência (município, estado, Brasil)
SELECT v.ano,
    SUM(CASE WHEN v.cod_municipio = $1
             THEN v.total_notif_viva ELSE 0 END)::int                          AS municipio,
    SUM(CASE WHEN m.uf_sigla = (SELECT uf_sigla FROM geo.municipio
                                 WHERE cod_ibge_6 = $1)
             THEN v.total_notif_viva ELSE 0 END)::int                          AS estado,
    SUM(v.total_notif_viva)::int                                               AS brasil
FROM violencia.violencia_municipio_ano v
JOIN geo.municipio m ON m.cod_ibge_6 = v.cod_municipio
GROUP BY v.ano
ORDER BY v.ano
```

---

## 8. Indicadores Nacionais e Painel Inicial

```mermaid
flowchart TD
    subgraph DB_Queries["Queries — Painel Inicial"]
        Q1["SELECT SUM(populacao_0a6_2022)\nFROM geo.municipio"]
        Q2["SELECT AVG(proporcao_pct)\nFROM educacao.frequencia_creche\nWHERE faixa_etaria='0_3' AND ano=2022"]
        Q3["SELECT AVG(cobertura_pct)\nFROM saude.cobertura_vacinal\nWHERE cod_vacina='021'\nAND cobertura_pct BETWEEN 1 AND 150"]
        Q4["SELECT COUNT(*)\nFROM saude.nascido_vivo WHERE ano=2023"]
        Q5["SELECT AVG(resultado_pct)\nFROM saude.previne_brasil\nWHERE cod_indicador=40"]
    end

    Q1 --> KPI1["👶 Pop. 0-6 anos\n~11,9 milhões"]
    Q2 --> KPI2["🏫 Cobertura Creche\n~38%"]
    Q3 --> KPI3["💉 Cobertura Vacinal TV\n~87%"]
    Q4 --> KPI4["🍼 Nascidos Vivos 2023\n~2,5 milhões"]
    Q5 --> KPI5["✅ Vacinas em Dia\nPrevine Brasil"]
```

### Gap de Matrículas em Creche (Painel Inicial)

```mermaid
flowchart LR
    POP["Censo 2022\nTotal pop 0-6 anos\n≈ 11.900.000"] -->|"× 4/7"| EST["Estimativa pop 0-3\n≈ 6.800.000"]
    MAT["Matrículas Creche\nCenso Escolar 2022\n≈ 4.100.000"] --> GAP
    EST --> GAP["Gap = 6.800.000 - 4.100.000\n≈ 2.700.000 crianças\nsem acesso à creche"]
    GAP --> EXIBE["Exibido em destaque\nno painel inicial"]
```

---

## 9. Indicadores SDG / UNICEF / PNE

### 9.1 Mapeamento de Indicadores Globais

```mermaid
mindmap
  root((Indicadores\nGlobais))
    SDG ONU
      SDG 3.2.1
        Taxa Mortalidade menores de 5 anos
        Meta: menos de 25 por 1.000 NV até 2030
      SDG 3.2.2
        Taxa Mortalidade Neonatal
        Meta: menos de 12 por 1.000 NV até 2030
      SDG 2.2.1
        Stunting - Baixa Estatura para a Idade
        Meta: menos de 10% até 2030
      SDG 2.2.2
        Wasting - Baixo Peso para a Altura
      SDG 4.2.1
        Desenvolvimento e Bem-estar infantil
        Creche 0-3 e Pré-escola 4-5
      SDG 16.9.1
        Registro de Nascimento
    PNE 2014-2024
      Meta 1A
        50% das crianças 0-3 em creche
      Meta 1B
        95% das crianças 4-5 em pré-escola
    UNICEF
      Baixo Peso ao Nascer
        menor de 2.500g ao nascer
      Aleitamento exclusivo
        até 6 meses
```

### 9.2 Fórmulas SDG

| Código SDG | Indicador | Fórmula | Tabela | Unidade |
|-----------|-----------|---------|--------|---------|
| **3.2.1** | Mortalidade < 5 anos | `(óbitos_0a4 / NV) × 1.000` | `saude.obito_infantil_municipio_ano` | por 1.000 NV |
| **3.2.2** | Mortalidade Neonatal | `(obitos_neonatal / NV) × 1.000` | idem | por 1.000 NV |
| **2.2.1** | Stunting | `AVG(pct_stunting)` WHERE fase_vida IN (2,3) | `nutricao.sisvan_municipio_ano` | % |
| **2.2.2** | Wasting | `AVG(pct_wasting)` | idem | % |
| **2.2.2** | Overweight | `AVG(pct_overweight)` | idem | % |
| **4.2.1** | Creche 0-3 | `proporcao_pct` WHERE faixa='0_3' | `educacao.frequencia_creche` | % |
| **4.2.1** | Pré-escola 4-5 | `proporcao_pct` WHERE faixa='4_5' | `educacao.frequencia_creche` | % |
| **16.9.1** | Registro nascimento | `pct_com_registro` | `demografia.registro_nascimento_municipio` | % |
| **3.b.1** | Cobertura Vacinal (TV) | `cobertura_pct` WHERE cod_vacina='021' | `saude.cobertura_vacinal` | % |

### 9.3 View Materializada SDG

```sql
-- Estrutura de indicadores.sdg_municipio_ano
CREATE MATERIALIZED VIEW indicadores.sdg_municipio_ano AS
SELECT
    m.cod_ibge_6,
    m.nome_municipio,
    m.uf_sigla,
    -- SDG 3.2.1
    o.taxa_mortalidade_5anos          AS sdg_3_2_1_mortalidade_5anos,
    -- SDG 3.2.2
    (o.obitos_neonatal_precoce + o.obitos_neonatal_tardio)
        / NULLIF(o.total_nv, 0) * 1000 AS sdg_3_2_2_mortalidade_neonatal,
    -- SDG 2.2.1
    s.pct_stunting                    AS sdg_2_2_1_stunting,
    -- SDG 2.2.2
    s.pct_wasting                     AS sdg_2_2_2_wasting,
    s.pct_overweight                  AS sdg_2_2_2_overweight,
    -- SDG 4.2.1
    fc_03.proporcao_pct               AS sdg_4_2_1_creche_0_3,
    fc_45.proporcao_pct               AS sdg_4_2_1_preescola_4_5,
    -- PNE Meta 1
    (fc_03.proporcao_pct >= 50)       AS pne_meta1a_creche_atingida,
    (fc_45.proporcao_pct >= 95)       AS pne_meta1b_preescola_atingida,
    -- UNICEF
    nv.pct_baixo_peso                 AS unicef_baixo_peso
FROM geo.municipio m
-- ... JOINs ...
```

---

## 10. Indicadores Nutricionais (SISVAN)

### 10.1 Fluxo SISVAN

```mermaid
flowchart TD
    SISVAN_RAW[SISVAN\nRegistros individuais\npor acompanhamento] --> ETL4[load_sisvan_municipio.py]

    ETL4 --> FASE{Fase de Vida}
    FASE -->|"cod=1\n< 6 meses"| F1[Lactente]
    FASE -->|"cod=2\n6m a 2 anos"| F2[Criança Pequena]
    FASE -->|"cod=3\n2 a 5 anos"| F3[Pré-escolar]

    F1 & F2 & F3 --> INDICES{Índices Antropométricos}
    INDICES -->|"Peso/Idade"| PI[Peso para Idade]
    INDICES -->|"Altura/Idade"| AI[Altura para Idade\nStunting]
    INDICES -->|"Peso/Altura"| PA[Peso para Altura\nWasting / Overweight]
    INDICES -->|"IMC/Idade"| IMC[IMC para Idade]

    PI & AI & PA & IMC --> AGR2[(nutricao.sisvan_municipio_ano\nagregado por município/ano/fase)]
```

### 10.2 Classificação Nutricional (OMS)

```mermaid
flowchart LR
    subgraph StuntingAI["Stunting — Altura/Idade (z-score)"]
        AI1["z < -3 → Muito baixa estatura"]
        AI2["-3 ≤ z < -2 → Baixa estatura"]
        AI3["-2 ≤ z ≤ +2 → Adequado"]
        AI4["z > +2 → Elevado para idade"]
    end

    subgraph WastingPA["Wasting — Peso/Altura (z-score)"]
        PA1["z < -3 → Magreza acentuada"]
        PA2["-3 ≤ z < -2 → Magreza"]
        PA3["-2 ≤ z ≤ +2 → Adequado"]
        PA4["+2 < z ≤ +3 → Risco de sobrepeso"]
        PA5["z > +3 → Sobrepeso/Obesidade"]
    end
```

#### Fórmulas SISVAN

| Indicador | Definição | Cálculo |
|-----------|-----------|---------|
| **% Stunting** | Baixa estatura para a idade | `(n_muito_baixa + n_baixa_estatura) / total_avaliados × 100` |
| **% Wasting** | Baixo peso para a altura | `(n_magreza_acentuada + n_magreza) / total_avaliados × 100` |
| **% Overweight** | Excesso de peso | `(n_risco_sobrepeso + n_sobrepeso + n_obesidade) / total_avaliados × 100` |
| **% Peso Adequado** | Peso na faixa normal | `n_adequado / total_avaliados × 100` |
| **Total Avaliados** | Crianças com medidas registradas | `COUNT(*)` por município/fase/ano |

> **Referência:** Curvas de crescimento da OMS (WHO Child Growth Standards, 2006) para crianças < 5 anos.

---

## 11. Comparativos Município × Estado × Brasil

Todos os eixos exibem o mesmo indicador em **três níveis** simultaneamente, permitindo contextualizar o município em relação ao seu estado e ao país.

```mermaid
graph LR
    IND[Indicador\nSelecionado]
    IND --> MUN["Município\nValor específico\ndo município selecionado"]
    IND --> UF["Estado (UF)\nAVG de todos os municípios\ndo mesmo estado"]
    IND --> BR["Brasil\nAVG de todos os\n5.570 municípios"]

    MUN & UF & BR --> CHART["Gráfico de Linha\n(série temporal)\nou\nBarras Comparativas"]
```

### Implementação SQL (Padrão)

```sql
-- Padrão utilizado em TODOS os indicadores com 3 níveis
WITH municipio_uf AS (
    SELECT uf_sigla FROM geo.municipio WHERE cod_ibge_6 = $1
)
SELECT
    ano,
    -- Nível Município
    MAX(CASE WHEN fc.cod_municipio = $1 THEN fc.proporcao_pct END)          AS municipio,
    -- Nível Estado
    ROUND(AVG(CASE WHEN m.uf_sigla = (SELECT uf_sigla FROM municipio_uf)
                   THEN fc.proporcao_pct END), 1)                           AS estado,
    -- Nível Brasil
    ROUND(AVG(fc.proporcao_pct), 1)                                         AS brasil
FROM tabela_indicador fc
JOIN geo.municipio m ON m.cod_ibge_6 = fc.cod_municipio
WHERE /* filtros específicos do indicador */
GROUP BY ano
ORDER BY ano
```

---

## 12. Análises Intersetoriais

### 12.1 Mapa Conceitual de Cruzamentos

```mermaid
graph TD
    subgraph Saude_Cross[Saúde]
        VAC[Cobertura Vacinal]
        NV[Nascidos Vivos]
        NUTR[Estado Nutricional]
    end

    subgraph Educacao_Cross[Educação]
        CRE[Matrículas Creche]
        POP_CR[Pop. 0-3 estimada]
    end

    subgraph Protecao_Cross[Proteção]
        NBF_C[Famílias NBF]
        CRAS_C[Atendimentos CRAS]
    end

    subgraph Violencia_Cross[Violência]
        VIVA[Notif. VIVA]
        D100_C[Disque 100]
    end

    VAC <-->|"Municípios com baixa\ncobertura vacinal\nvs. vulnerabilidade\nsocial (NBF)"| NBF_C
    NV <-->|"Nascidos 2023\nvs. demanda futura\npor creche"| CRE
    NUTR <-->|"Desnutrição\nvs. cobertura CRAS"| CRAS_C
    VIVA <-->|"Subnotificação:\nVIVA vs. Disque 100"| D100_C
    POP_CR <-->|"Gap de vagas"| CRE
```

### 12.2 Análise: Demanda Futura por Creche

```mermaid
flowchart TD
    NV2023["Nascidos Vivos 2023\n(SINASC)\n≈ 2,5 milhões"] -->|"Tornam-se\ncrianças 0-3\nem 2024-2027"| DEM["Demanda Projetada\npor vagas em Creche"]

    COB_AT["Cobertura Atual\n(Censo 2022)\n≈ 38% das crianças 0-3"] --> GAP_ATUAL["Gap Atual\n≈ 2,7 milhões\nsem acesso"]

    DEM --> PROJ["Projeção:\n+2,5M nascimentos/ano\n+ crescimento pop existente\n= pressão crescente\nsobre oferta de creches"]

    GAP_ATUAL & PROJ --> META_PNE["Meta PNE:\n50% de cobertura\nem creche\nATÉ 2024"]
```

### 12.3 Correlação Vacina × Vulnerabilidade

| Município | Cobertura TV D1 | Famílias NBF | Interpretação |
|-----------|----------------|--------------|---------------|
| Alta cobertura + Alto NBF | > 95% | > 30% pop | Boa cobertura universal |
| Baixa cobertura + Alto NBF | < 70% | > 30% pop | ⚠️ Alerta — vulneráveis desprotegidos |
| Baixa cobertura + Baixo NBF | < 70% | < 10% pop | Pode ter subnotificação |

---

## 13. Tabela Consolidada de Indicadores

| # | Eixo | Indicador | Fórmula/Valor | Fonte | Tabela | Ano | Unidade |
|---|------|-----------|--------------|-------|--------|-----|---------|
| 1 | Nacional | Pop. 0-6 anos | `SUM(populacao_0a6_2022)` | Censo 2022 | `geo.municipio` | 2022 | Pessoas |
| 2 | Nacional | Cobertura Creche | `AVG(proporcao_pct)` faixa=0_3 | Censo Escolar | `educacao.frequencia_creche` | 2022 | % |
| 3 | Nacional | Cobertura Pré-escola | `AVG(proporcao_pct)` faixa=4_5 | Censo Escolar | idem | 2022 | % |
| 4 | Nacional | Cobertura Vacinal TV | `AVG` filtro 1-150% | PNI | `saude.cobertura_vacinal` | 2019 | % |
| 5 | Nacional | Nascidos Vivos | `COUNT(*)` | SINASC | `saude.nascido_vivo` | 2023 | Nascimentos |
| 6 | Nacional | Gap Matrículas | Pop_0a3 - Matrículas | Composite | Calculado | 2022 | Crianças |
| 7 | Saúde | % Pré-natal Adequado | consultas=4 / (total - ignorado) | SINASC | `saude.nascido_vivo` | 2023 | % |
| 8 | Saúde | % Prematuridade | semanas<37 / total | SINASC | idem | 2023 | % |
| 9 | Saúde | % Baixo Peso | peso<2.500g / total | SINASC | idem | 2023 | % |
| 10 | Saúde | TMI | óbitos_<1a / NV × 1.000 | SIM+SINASC | `saude.obito_infantil_municipio_ano` | 2022 | /1.000 NV |
| 11 | Saúde | Mortalidade Neonatal | óbitos_0-27d / NV × 1.000 | SIM | idem | 2022 | /1.000 NV |
| 12 | Saúde | Internações Pediatria | `COUNT(*)` 0-6 anos | SIH | `saude.internacao` | 2023 | Internações |
| 13 | Saúde | Cobertura TV D1 | `cobertura_pct` cod_vacina=021 | PNI | `saude.cobertura_vacinal` | 2019 | % |
| 14 | Saúde | Previne Brasil — Pré-natal | `resultado_pct` ind=10 | SISAB | `saude.previne_brasil` | 2024 | % |
| 15 | Saúde | Previne Brasil — Vacinas | `resultado_pct` ind=40 | SISAB | idem | 2024 | % |
| 16 | Saúde | Previne Brasil — Desenvolvimento | `resultado_pct` ind=50 | SISAB | idem | 2024 | % |
| 17 | Nutrição | % Stunting | (muito_baixa+baixa) / total × 100 | SISVAN | `nutricao.sisvan_municipio_ano` | 2023 | % |
| 18 | Nutrição | % Wasting | (magreza_ac+magreza) / total × 100 | SISVAN | idem | 2023 | % |
| 19 | Nutrição | % Overweight | (risco+sobrepeso+obesidade) / total × 100 | SISVAN | idem | 2023 | % |
| 20 | Educação | Cobertura Creche (mun) | `proporcao_pct` faixa=0_3 | Censo Escolar | `educacao.frequencia_creche` | 2022 | % |
| 21 | Educação | Cobertura Pré-escola (mun) | `proporcao_pct` faixa=4_5 | Censo Escolar | idem | 2022 | % |
| 22 | Educação | Matrículas Creche | `SUM(total)` | Censo Escolar | idem | 2022 | Matrículas |
| 23 | Educação | Gap Matrículas (mun) | pop_0a3 - matrículas | Composite | Calculado | 2022 | Crianças |
| 24 | Educação | IDEB Fundamental I | nota INEP | INEP | `educacao.ideb_municipio` | 2023 | Nota 0-10 |
| 25 | Dignidade | Famílias NBF | `quantidade_dezembro` prog=NBF | Portal Transp. | `protecao_social.beneficios_municipio_ano` | 2024 | Famílias |
| 26 | Dignidade | Beneficiários BPC | `quantidade_dezembro` prog=BPC | Portal Transp. | idem | 2024 | Pessoas |
| 27 | Dignidade | Atendimentos CRAS | `SUM(total_atendimentos)` | SUAS | `protecao_social.suas_municipio_ano` | 2023 | Atendimentos |
| 28 | Dignidade | Score Políticas Municipais | SUM(booleanos) 0-8 | MUNIC 2023 | `protecao_social.munic_primeira_infancia` | 2023 | Score |
| 29 | Violência | Total Notif. VIVA | `SUM(total_notif_viva)` | SINAN VIVA | `violencia.violencia_municipio_ano` | 2022 | Notificações |
| 30 | Violência | Notif. Violência Sexual | `SUM(notif_sexual)` | SINAN VIVA | idem | 2022 | Notificações |
| 31 | Violência | Denúncias Disque 100 | `COUNT(*)` | MDH | `violencia.disque100` | 2024-2025 | Denúncias |

---

## 14. Limitações e Notas Metodológicas

```mermaid
flowchart TD
    subgraph Limitações
        L1["🔴 Subnotificação\nVIOLÊNCIA\nEstimativa: 10-20x\nsubnotificação no SINAN VIVA"]
        L2["🟠 Defasagem Temporal\nSIH/SIM têm atraso de\n3-6 meses pós-mês"]
        L3["🟠 PNI descontinuado\nDados via DATASUS\napenas até 2019\nAPI DEMAS com 503"]
        L4["🟡 Cobertura >100%\nEm alguns municípios,\ncobertura vacinal excede 100%\n(denominador subestimado)\n→ Filtro: excluir >150%"]
        L5["🟡 SISVAN parcial\nNem todos os municípios\ntêm cobertura uniforme\nno SISVAN"]
        L6["🟡 Censo Escolar 2022\nDados de frequência mais\nrecentes disponíveis\nsão de 2022"]
        L7["🟢 BPC amplo\nBPC inclui todos\nos beneficiários,\nnão apenas 0-6 anos"]
        L8["🟢 Proporção 4/7\nEstimativa da pop 0-3\nbaseada em pop 0-6\n÷ 7 faixas × 4"]
    end
```

### Regras de Qualidade Aplicadas nos ETLs

| Dado | Validação | Ação se Inválido |
|------|-----------|-----------------|
| `semanas_gestacao` SINASC | 20 ≤ valor ≤ 45 | Excluído |
| `peso_gramas` SINASC | 200 ≤ valor ≤ 9.000 | Excluído |
| `raca_cor` SINASC | valor ∈ {1,2,3,4,5,9} | Mantido como 9 (ignorado) |
| `consultas_prenatal` SINASC | valor ∈ {1,2,3,4,9} | Excluído do cálculo se 9 |
| `cod_municipio` (todos) | 6 dígitos numéricos | Normalizado ou descartado |
| `cobertura_pct` PNI | 1 ≤ valor ≤ 150 | Excluído dos indicadores nacionais |
| `cod_idade` SIH | COD_IDADE ∈ {2,3,4} AND IDADE ≤ 6 | Excluído |
| Faixas etárias SISVAN | fase_vida ∈ {1,2,3} | Excluído |

### Glossário de Abreviações

| Sigla | Significado |
|-------|-------------|
| NV | Nascidos Vivos |
| TMI | Taxa de Mortalidade Infantil |
| TV | Tríplice Viral |
| APS | Atenção Primária à Saúde |
| PAEFI | Serviço de Proteção e Atendimento Especializado a Famílias e Indivíduos |
| RMA | Registro Mensal de Atendimentos (SUAS) |
| AIH | Autorização de Internação Hospitalar |
| DO | Declaração de Óbito |
| SDG | Sustainable Development Goals (ODS) |
| PNE | Plano Nacional de Educação |
| OMS | Organização Mundial da Saúde |
| IBGE | Instituto Brasileiro de Geografia e Estatística |
| INEP | Instituto Nacional de Estudos e Pesquisas Educacionais |
| CGPNI | Coordenação Geral do Programa Nacional de Imunizações |
| SISAB | Sistema de Informação em Saúde para a Atenção Básica |
| MDH | Ministério dos Direitos Humanos |
| MDS | Ministério do Desenvolvimento Social |

---

*Documentação técnica gerada em 21/05/2026 — CPqD / INSP5*
*Baseada na análise do código-fonte, queries SQL e scripts ETL do Observatório da Primeira Infância.*
