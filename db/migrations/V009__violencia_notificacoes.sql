-- db/migrations/V009__violencia_notificacoes.sql
SET search_path = violencia, public;

-- SINAN/VIVA — Notificações de Violência contra Criança
CREATE TABLE violencia.notificacao_viva (
    id                  BIGSERIAL    PRIMARY KEY,
    ano                 SMALLINT     NOT NULL,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    cod_municipio_notif CHAR(6)      REFERENCES geo.municipio(cod_ibge_6),
    cod_municipio_res   CHAR(6)      REFERENCES geo.municipio(cod_ibge_6),
    -- Vítima
    idade_anos          SMALLINT     CHECK (idade_anos BETWEEN 0 AND 6),
    sexo                CHAR(1),
    raca_cor            SMALLINT     REFERENCES dim.raca_cor(codigo),
    -- Violência
    tipo_violencia_id   SMALLINT     REFERENCES dim.tipo_violencia(codigo),
    violencia_fisica    BOOLEAN      NOT NULL DEFAULT FALSE,
    violencia_sexual    BOOLEAN      NOT NULL DEFAULT FALSE,
    violencia_psicolog  BOOLEAN      NOT NULL DEFAULT FALSE,
    negligencia         BOOLEAN      NOT NULL DEFAULT FALSE,
    trabalho_infantil   BOOLEAN      NOT NULL DEFAULT FALSE,
    -- Agressor
    relacao_agressor    SMALLINT,    -- 1=pai 2=mãe 3=padrasto etc.
    agressor_sexo       CHAR(1),
    -- Desfecho
    encaminhamento      SMALLINT,
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_viva_municipio ON violencia.notificacao_viva (cod_municipio_res, ano);
CREATE INDEX idx_viva_tipo ON violencia.notificacao_viva (tipo_violencia_id, ano);
CREATE INDEX idx_viva_sexual ON violencia.notificacao_viva (violencia_sexual, ano) WHERE violencia_sexual = TRUE;

COMMENT ON TABLE violencia.notificacao_viva IS 'SINAN/VIVA — Violência 0-6 anos. SDG 16.2.1. Subnotificação ~10-20%.';

-- Disque 100 — Denúncias (microdados 2024-2025)
CREATE TABLE violencia.disque100 (
    id                  BIGSERIAL    PRIMARY KEY,
    ano                 SMALLINT     NOT NULL,
    semestre            SMALLINT     NOT NULL,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    uf_sigla            CHAR(2)      REFERENCES geo.uf(sigla),
    cod_municipio       CHAR(6)      REFERENCES geo.municipio(cod_ibge_6),
    -- Vítima
    faixa_etaria_vitima VARCHAR(20),
    sexo_vitima         CHAR(1),
    -- Violação
    tipo_violacao       VARCHAR(60),
    subtipo_violacao    VARCHAR(80),
    -- Violador
    vinculo_violador    VARCHAR(60),
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_d100_municipio ON violencia.disque100 (cod_municipio, ano, semestre);
CREATE INDEX idx_d100_faixa ON violencia.disque100 (faixa_etaria_vitima, ano);

-- Atlas da Violência — Séries históricas agregadas
CREATE TABLE violencia.atlas_serie (
    id                  SERIAL       PRIMARY KEY,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    indicador           VARCHAR(60)  NOT NULL,  -- 'homicidios_total','estupros', etc.
    nivel               VARCHAR(10)  NOT NULL,  -- 'municipio','uf','brasil'
    cod_municipio       CHAR(6)      REFERENCES geo.municipio(cod_ibge_6),
    uf_sigla            CHAR(2)      REFERENCES geo.uf(sigla),
    ano                 SMALLINT     NOT NULL,
    valor               NUMERIC(12,4),
    valor_por_100k      NUMERIC(8,2),
    populacao_referencia INTEGER
);

CREATE INDEX idx_atlas_indicador ON violencia.atlas_serie (indicador, nivel, ano);
CREATE INDEX idx_atlas_municipio ON violencia.atlas_serie (cod_municipio, indicador, ano);

-- Pré-agregado violência por município/ano
CREATE TABLE violencia.violencia_municipio_ano (
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano                 SMALLINT     NOT NULL,
    total_notif_viva    INTEGER      NOT NULL DEFAULT 0,
    notif_fisica        INTEGER      NOT NULL DEFAULT 0,
    notif_sexual        INTEGER      NOT NULL DEFAULT 0,
    notif_psicologica   INTEGER      NOT NULL DEFAULT 0,
    notif_negligencia   INTEGER      NOT NULL DEFAULT 0,
    total_disque100     INTEGER      NOT NULL DEFAULT 0,
    estupro_vulneravel  INTEGER,     -- SINESP: vítima <14 anos
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    PRIMARY KEY (cod_municipio, ano)
);
