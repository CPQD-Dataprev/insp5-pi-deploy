-- db/migrations/V011__demografia_registro_civil.sql
SET search_path = demografia, public;

-- Censo Demográfico 2022 — População por idade e município
CREATE TABLE demografia.populacao_municipio (
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano_censo           SMALLINT     NOT NULL,
    idade_anos          SMALLINT     NOT NULL CHECK (idade_anos BETWEEN 0 AND 6),
    sexo                CHAR(1),     -- M/F/T (total)
    total               INTEGER      NOT NULL,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    PRIMARY KEY (cod_municipio, ano_censo, idade_anos, sexo)
);

CREATE INDEX idx_pop_municipio ON demografia.populacao_municipio (cod_municipio, ano_censo);

COMMENT ON TABLE demografia.populacao_municipio IS 'Censo 2022 SIDRA tabela 9514 — pop 0-6 por município. Base para cálculo de taxas.';

-- Registro Civil IBGE — Nascimentos e Óbitos por município
CREATE TABLE demografia.registro_civil_municipio_ano (
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano                 SMALLINT     NOT NULL,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    -- Nascimentos
    nascimentos_total           INTEGER,
    nascimentos_masculino       INTEGER,
    nascimentos_feminino        INTEGER,
    nascimentos_parto_normal    INTEGER,
    nascimentos_parto_cesareo   INTEGER,
    nascimentos_mae_menor18     INTEGER,
    -- Óbitos infantis (<1 ano)
    obitos_menores_1ano         INTEGER,
    -- Óbitos 1-4 anos
    obitos_1_4anos              INTEGER,
    -- Óbitos fetais
    obitos_fetais               INTEGER,
    -- Indicadores calculados
    prop_cesareas_pct           NUMERIC(5,2) GENERATED ALWAYS AS (
        CASE WHEN nascimentos_total > 0
        THEN ROUND((nascimentos_parto_cesareo::NUMERIC / nascimentos_total) * 100, 2)
        ELSE NULL END
    ) STORED,
    PRIMARY KEY (cod_municipio, ano)
);

-- PNAD Contínua — Arranjos domiciliares com crianças
CREATE TABLE demografia.arranjo_domiciliar_uf_ano (
    uf_sigla            CHAR(2)      NOT NULL REFERENCES geo.uf(sigla),
    ano                 SMALLINT     NOT NULL,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    tipo_arranjo        VARCHAR(40)  NOT NULL,  -- 'casal_com_filhos','monoparental_feminino','monoparental_masculino','unipessoal','outro'
    tem_crianca_0a6     BOOLEAN,
    total_domicilios    INTEGER,
    proporcao_pct       NUMERIC(5,2),
    PRIMARY KEY (uf_sigla, ano, tipo_arranjo)
);

COMMENT ON TABLE demografia.arranjo_domiciliar_uf_ano IS 'PNAD Contínua SIDRA 6788 + Censo 2022 tabela 11 — monoparentalidade.';

-- Registro de Nascimento (SDG 16.9.1)
CREATE TABLE demografia.registro_nascimento_municipio (
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano                 SMALLINT     NOT NULL,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    total_criancas_ate5         INTEGER,
    com_registro_nascimento     INTEGER,
    sem_registro_nascimento     INTEGER,
    pct_com_registro            NUMERIC(5,2) GENERATED ALWAYS AS (
        CASE WHEN total_criancas_ate5 > 0
        THEN ROUND((com_registro_nascimento::NUMERIC / total_criancas_ate5) * 100, 2)
        ELSE NULL END
    ) STORED,
    PRIMARY KEY (cod_municipio, ano)
);

COMMENT ON TABLE demografia.registro_nascimento_municipio IS 'Censo 2022 + Registro Civil — SDG 16.9.1';
