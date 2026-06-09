-- db/migrations/V002__dim_geografica.sql
SET search_path = geo, public;

-- Regiões do Brasil
CREATE TABLE geo.regiao (
    id        SMALLINT PRIMARY KEY,
    sigla     CHAR(2)      NOT NULL UNIQUE,
    nome      VARCHAR(20)  NOT NULL
);

INSERT INTO geo.regiao VALUES
    (1, 'N',  'Norte'),
    (2, 'NE', 'Nordeste'),
    (3, 'SE', 'Sudeste'),
    (4, 'S',  'Sul'),
    (5, 'CO', 'Centro-Oeste');

-- Unidades Federativas
CREATE TABLE geo.uf (
    cod_uf    SMALLINT     PRIMARY KEY,    -- código IBGE 2 dígitos
    sigla     CHAR(2)      NOT NULL UNIQUE,
    nome      VARCHAR(50)  NOT NULL,
    regiao_id SMALLINT     NOT NULL REFERENCES geo.regiao(id)
);

-- Municípios (5.570 conforme Censo 2022)
CREATE TABLE geo.municipio (
    cod_ibge      CHAR(7)      PRIMARY KEY,  -- 7 dígitos com dígito verificador
    cod_ibge_6    CHAR(6)      NOT NULL UNIQUE, -- 6 dígitos (padrão DATASUS)
    nome          VARCHAR(100) NOT NULL,
    nome_norm     VARCHAR(100) GENERATED ALWAYS AS (public.immutable_unaccent(lower(nome))) STORED,
    uf_sigla      CHAR(2)      NOT NULL REFERENCES geo.uf(sigla),
    cod_uf        SMALLINT     NOT NULL REFERENCES geo.uf(cod_uf),
    regiao_id     SMALLINT     NOT NULL REFERENCES geo.regiao(id),
    capital       BOOLEAN      NOT NULL DEFAULT FALSE,
    populacao_2022 INTEGER,    -- do Censo Demográfico 2022
    populacao_0a6_2022 INTEGER, -- crianças 0-6 anos (SIDRA tabela 9514)
    lat           NUMERIC(9,6),
    lon           NUMERIC(9,6),
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_municipio_nome_trgm ON geo.municipio USING GIN (nome_norm gin_trgm_ops);
CREATE INDEX idx_municipio_uf ON geo.municipio (uf_sigla);
CREATE INDEX idx_municipio_cod6 ON geo.municipio (cod_ibge_6);

COMMENT ON TABLE geo.municipio IS 'Municípios brasileiros — base para FK em todas as tabelas fato';
COMMENT ON COLUMN geo.municipio.cod_ibge IS 'Código IBGE 7 dígitos (com dígito verificador)';
COMMENT ON COLUMN geo.municipio.cod_ibge_6 IS 'Código IBGE 6 dígitos — padrão DATASUS/SUS';
COMMENT ON COLUMN geo.municipio.populacao_0a6_2022 IS 'SIDRA tabela 9514, Censo 2022';
