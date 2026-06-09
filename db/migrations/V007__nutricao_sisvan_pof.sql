-- db/migrations/V007__nutricao_sisvan_pof.sql
SET search_path = nutricao, public;

-- SISVAN — Estado Nutricional de Crianças 0-5 anos
-- (13,5 milhões de registros — particionar por ano obrigatório)
CREATE TABLE nutricao.sisvan_crianca (
    id                  BIGSERIAL    NOT NULL,
    ano                 SMALLINT     NOT NULL,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    fase_vida_codigo    SMALLINT     NOT NULL REFERENCES dim.fase_vida(codigo),
    -- Demográfico
    idade_anos          SMALLINT,
    sexo                CHAR(1),     -- M/F
    raca_cor            SMALLINT     REFERENCES dim.raca_cor(codigo),
    escolaridade_resp   SMALLINT     REFERENCES dim.escolaridade(codigo),
    -- Estado nutricional (classificação WHO/SISVAN)
    peso_altura         VARCHAR(20),  -- 'magreza_acentuada','magreza','adequado','risco_sobrepeso','sobrepeso','obesidade'
    altura_idade        VARCHAR(20),  -- 'muito_baixa','baixa','adequada','elevada'
    peso_idade          VARCHAR(20),  -- categorias WHO
    imc_idade           VARCHAR(20),
    -- Flags SDG (SDG 2.2.1 stunting, SDG 2.2.2 wasting/overweight)
    stunting            BOOLEAN GENERATED ALWAYS AS (altura_idade IN ('muito_baixa_estatura', 'baixa_estatura')) STORED,
    wasting             BOOLEAN GENERATED ALWAYS AS (peso_altura IN ('magreza_acentuada', 'magreza')) STORED,
    overweight          BOOLEAN GENERATED ALWAYS AS (peso_altura IN ('risco_sobrepeso', 'sobrepeso', 'obesidade')) STORED,
    -- Programa social
    bolsa_familia       BOOLEAN,
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW()
) PARTITION BY LIST (ano);

-- Criar partições por ano
CREATE TABLE nutricao.sisvan_crianca_2022 PARTITION OF nutricao.sisvan_crianca FOR VALUES IN (2022);
CREATE TABLE nutricao.sisvan_crianca_2023 PARTITION OF nutricao.sisvan_crianca FOR VALUES IN (2023);
CREATE TABLE nutricao.sisvan_crianca_2024 PARTITION OF nutricao.sisvan_crianca FOR VALUES IN (2024);
CREATE TABLE nutricao.sisvan_crianca_outros PARTITION OF nutricao.sisvan_crianca DEFAULT;

CREATE INDEX idx_sisvan_municipio ON nutricao.sisvan_crianca (cod_municipio, ano);
CREATE INDEX idx_sisvan_stunting ON nutricao.sisvan_crianca (stunting, ano) WHERE stunting = TRUE;
CREATE INDEX idx_sisvan_wasting ON nutricao.sisvan_crianca (wasting, ano) WHERE wasting = TRUE;

COMMENT ON TABLE nutricao.sisvan_crianca IS 'SISVAN — 13,5M registros nutricionais 0-5 anos (2022-2023). SDG 2.2.1 stunting, SDG 2.2.2 wasting/overweight.';

-- Pré-agregado por município/ano (para queries do portal)
CREATE TABLE nutricao.sisvan_municipio_ano (
    cod_municipio           CHAR(6)     NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano                     SMALLINT    NOT NULL,
    fase_vida_codigo        SMALLINT    NOT NULL REFERENCES dim.fase_vida(codigo),
    total_avaliados         INTEGER     NOT NULL DEFAULT 0,
    pct_stunting            NUMERIC(5,2),   -- SDG 2.2.1
    pct_wasting             NUMERIC(5,2),   -- SDG 2.2.2
    pct_overweight          NUMERIC(5,2),   -- SDG 2.2.2
    pct_adequado_altura     NUMERIC(5,2),
    pct_adequado_peso       NUMERIC(5,2),
    fonte_id                SMALLINT    NOT NULL REFERENCES dim.fonte_dado(id),
    PRIMARY KEY (cod_municipio, ano, fase_vida_codigo)
);

-- ENANI 2019 — Pesquisa Nacional de Alimentação Infantil
CREATE TABLE nutricao.enani_crianca (
    id                  BIGSERIAL    PRIMARY KEY,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    regiao_id           SMALLINT     REFERENCES geo.regiao(id),
    faixa_etaria_meses  VARCHAR(20),
    sexo                CHAR(1),
    -- Aleitamento
    aleitamento_exclusivo_ate6m BOOLEAN,
    aleitamento_continuado      BOOLEAN,
    -- Nutrição
    stunting            BOOLEAN,
    wasting             BOOLEAN,
    overweight          BOOLEAN,
    anemia              BOOLEAN,
    deficiencia_vitamina_a BOOLEAN,
    deficiencia_vitamina_d BOOLEAN,
    -- Consumo alimentar
    consumo_ultraprocessados BOOLEAN,
    consumo_frutas_legumes   BOOLEAN,
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

-- POF 2017-2018 — Insegurança Alimentar por Faixa de Renda
CREATE TABLE nutricao.pof_inseguranca_alimentar (
    id                  SERIAL       PRIMARY KEY,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    uf_sigla            CHAR(2)      REFERENCES geo.uf(sigla),
    faixa_renda         VARCHAR(40),
    nivel_inseguranca   VARCHAR(30),  -- 'seguro','leve','moderada','grave'
    proporcao_pct       NUMERIC(5,2),
    tem_crianca_menor18 BOOLEAN,      -- classificação EBIA diferenciada com crianças
    ano_referencia      SMALLINT     NOT NULL DEFAULT 2018,
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);
