-- db/migrations/V006__saude_internacoes_vacinas.sql
SET search_path = saude, public;

-- SIH — Internações Hospitalares (0-6 anos)
CREATE TABLE saude.internacao_infantil (
    id                  BIGSERIAL    PRIMARY KEY,
    ano                 SMALLINT     NOT NULL,
    mes                 SMALLINT     NOT NULL,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    cnes                VARCHAR(7)   REFERENCES saude.estabelecimento(cnes),
    cod_municipio_res   CHAR(6)      REFERENCES geo.municipio(cod_ibge_6),
    cod_municipio_inter CHAR(6)      REFERENCES geo.municipio(cod_ibge_6),
    -- Paciente
    idade_dias          SMALLINT,
    idade_meses         SMALLINT,
    idade_anos          SMALLINT,
    sexo                SMALLINT,
    raca_cor            SMALLINT     REFERENCES dim.raca_cor(codigo),
    -- Internação
    diag_principal      VARCHAR(5)   REFERENCES dim.cid10(codigo),
    diag_capitulo       CHAR(2),
    dias_permanencia    SMALLINT,
    obito               BOOLEAN      NOT NULL DEFAULT FALSE,
    valor_total         NUMERIC(10,2),
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_intern_municipio ON saude.internacao_infantil (cod_municipio_res, ano, mes);
CREATE INDEX idx_intern_cid ON saude.internacao_infantil (diag_capitulo, ano);
CREATE INDEX idx_intern_cnes ON saude.internacao_infantil (cnes, ano);

-- PNI — Cobertura Vacinal por Município/Ano
CREATE TABLE saude.cobertura_vacinal (
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano                 SMALLINT     NOT NULL,
    cod_vacina          VARCHAR(5)   NOT NULL REFERENCES dim.vacina(codigo),
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    doses_aplicadas     INTEGER,
    populacao_alvo      INTEGER,
    cobertura_pct       NUMERIC(6,2),  -- doses/pop * 100
    meta_pct            NUMERIC(5,2),  -- meta PNI (ex: 95.00)
    atingiu_meta        BOOLEAN GENERATED ALWAYS AS (cobertura_pct >= meta_pct) STORED,
    PRIMARY KEY (cod_municipio, ano, cod_vacina)
);

CREATE INDEX idx_vacina_ano ON saude.cobertura_vacinal (ano, cod_vacina);
CREATE INDEX idx_vacina_meta ON saude.cobertura_vacinal (atingiu_meta, ano, cod_vacina) WHERE atingiu_meta = FALSE;

COMMENT ON TABLE saude.cobertura_vacinal IS 'PNI — Cobertura vacinal por município 1994-2019. SDG 3.b.1.';
COMMENT ON COLUMN saude.cobertura_vacinal.atingiu_meta IS 'Calculado: cobertura >= meta PNI';

-- SISAB — Indicadores Previne Brasil por Município/Quadrimestre
CREATE TABLE saude.previne_brasil (
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano                 SMALLINT     NOT NULL,
    quadrimestre        SMALLINT     NOT NULL CHECK (quadrimestre IN (1,2,3)),
    cod_indicador       SMALLINT     NOT NULL,
    descricao_indicador VARCHAR(200),
    numerador           INTEGER,
    denominador         INTEGER,
    resultado_pct       NUMERIC(6,2),
    meta_pct            NUMERIC(5,2),
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    PRIMARY KEY (cod_municipio, ano, quadrimestre, cod_indicador)
);

COMMENT ON TABLE saude.previne_brasil IS 'SISAB/Previne Brasil — indicadores APS por município 2024. Indicador 50 = vacinação infantil.';
