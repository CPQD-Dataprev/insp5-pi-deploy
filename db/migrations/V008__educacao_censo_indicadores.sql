-- db/migrations/V008__educacao_censo_indicadores.sql
SET search_path = educacao, public;

-- Escola (Censo Escolar INEP)
CREATE TABLE educacao.escola (
    co_entidade         CHAR(8)      PRIMARY KEY,  -- código INEP
    no_entidade         VARCHAR(100) NOT NULL,
    nome_norm           VARCHAR(100) GENERATED ALWAYS AS (public.immutable_unaccent(lower(no_entidade))) STORED,
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    tp_dependencia      SMALLINT,    -- 1=federal 2=estadual 3=municipal 4=privada
    tp_localizacao      SMALLINT,    -- 1=urbana 2=rural
    in_creche           BOOLEAN      NOT NULL DEFAULT FALSE,
    in_pre_escola       BOOLEAN      NOT NULL DEFAULT FALSE,
    -- Infraestrutura
    in_agua_rede_publica    BOOLEAN,
    in_esgoto_rede_publica  BOOLEAN,
    in_energia_rede_publica BOOLEAN,
    in_banheiro             BOOLEAN,
    -- Situação
    tp_situacao_funcionamento SMALLINT,  -- 1=ativa
    ano_censo           SMALLINT     NOT NULL,
    ativo               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_escola_municipio ON educacao.escola (cod_municipio);
CREATE INDEX idx_escola_creche ON educacao.escola (in_creche, cod_municipio) WHERE in_creche = TRUE;
CREATE INDEX idx_escola_nome_trgm ON educacao.escola USING GIN (nome_norm gin_trgm_ops);

-- Turmas (Censo Escolar)
CREATE TABLE educacao.turma (
    id                  BIGSERIAL    PRIMARY KEY,
    co_entidade         CHAR(8)      NOT NULL REFERENCES educacao.escola(co_entidade),
    ano_censo           SMALLINT     NOT NULL,
    tp_etapa_ensino     SMALLINT     NOT NULL,  -- 1=creche 2=pré-escola
    nu_alunos           SMALLINT,
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id)
);

CREATE INDEX idx_turma_escola ON educacao.turma (co_entidade, ano_censo);
CREATE INDEX idx_turma_etapa ON educacao.turma (tp_etapa_ensino, ano_censo);

-- Frequência à creche/pré-escola (PNAD Contínua / Censo 2022 — agregado)
CREATE TABLE educacao.frequencia_creche (
    cod_municipio       CHAR(6)      REFERENCES geo.municipio(cod_ibge_6),
    uf_sigla            CHAR(2)      REFERENCES geo.uf(sigla),
    nivel               VARCHAR(10)  NOT NULL,  -- 'brasil','regiao','uf','municipio'
    ano                 SMALLINT     NOT NULL,
    faixa_etaria        VARCHAR(10)  NOT NULL,  -- '0_3','4_5','0_5'
    raca_cor            SMALLINT     REFERENCES dim.raca_cor(codigo),
    frequenta           BOOLEAN      NOT NULL,
    total               INTEGER      NOT NULL,
    proporcao_pct       NUMERIC(5,2),
    motivo_nao_frequencia VARCHAR(60), -- para faixa 0-3 não matriculados
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    CONSTRAINT chk_nivel CHECK (nivel IN ('brasil','regiao','uf','municipio'))
);

CREATE INDEX idx_freq_municipio ON educacao.frequencia_creche (cod_municipio, ano);
CREATE INDEX idx_freq_uf ON educacao.frequencia_creche (uf_sigla, ano);

COMMENT ON TABLE educacao.frequencia_creche IS 'PNAD Contínua + Censo 2022 — SDG 4.2.1 e 4.2.2. PNE Meta 1: 50% creche.';

-- Indicadores docentes INEP por município
CREATE TABLE educacao.indicador_docente (
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano                 SMALLINT     NOT NULL,
    etapa               VARCHAR(15)  NOT NULL,  -- 'creche','pre_escola','ei_total'
    ind_afd             NUMERIC(5,2),  -- Adequação da Formação Docente (%)
    ind_dsu             NUMERIC(5,2),  -- Docentes com Ensino Superior (%)
    ind_ird             NUMERIC(5,2),  -- Regularidade Docente
    ind_atu             NUMERIC(5,2),  -- Alunos por Turma
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    PRIMARY KEY (cod_municipio, ano, etapa)
);

-- Resumo creche/pré-escola por município/ano (Censo Escolar)
CREATE TABLE educacao.censo_escolar_municipio_ano (
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano                 SMALLINT     NOT NULL,
    total_escolas_creche        INTEGER NOT NULL DEFAULT 0,
    total_escolas_preescola     INTEGER NOT NULL DEFAULT 0,
    total_matriculas_creche     INTEGER NOT NULL DEFAULT 0,
    total_matriculas_preescola  INTEGER NOT NULL DEFAULT 0,
    matriculas_creche_pub       INTEGER NOT NULL DEFAULT 0,
    matriculas_creche_priv      INTEGER NOT NULL DEFAULT 0,
    matriculas_preescola_pub    INTEGER NOT NULL DEFAULT 0,
    matriculas_preescola_priv   INTEGER NOT NULL DEFAULT 0,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    PRIMARY KEY (cod_municipio, ano)
);
