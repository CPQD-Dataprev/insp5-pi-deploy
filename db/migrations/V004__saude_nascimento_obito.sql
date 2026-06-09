-- db/migrations/V004__saude_nascimento_obito.sql
SET search_path = saude, public;

-- SINASC — Nascidos Vivos
CREATE TABLE saude.nascido_vivo (
    id                  BIGSERIAL    PRIMARY KEY,
    ano                 SMALLINT     NOT NULL,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    -- Localização
    cod_municipio_nasc  CHAR(6)      REFERENCES geo.municipio(cod_ibge_6),
    cod_municipio_res   CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    -- Mãe
    idade_mae           SMALLINT,
    escolaridade_mae    SMALLINT     REFERENCES dim.escolaridade(codigo),
    raca_cor_mae        SMALLINT     REFERENCES dim.raca_cor(codigo),
    estado_civil_mae    SMALLINT,    -- 1=solteira 2=casada 3=viúva 4=sep/div 9=ign
    -- Gestação
    consultas_prenatal  SMALLINT,    -- 1-7+ conforme SINASC
    semanas_gestacao    SMALLINT,
    gestacao_risco      BOOLEAN,
    tipo_gravidez       SMALLINT,    -- 1=única 2=dupla 3=tripla+ 9=ign
    -- Parto
    tipo_parto          SMALLINT     REFERENCES dim.tipo_parto(codigo),
    local_nascimento    SMALLINT,    -- 1=hospital 2=outro estab 3=domicílio 4=outros
    -- Recém-nascido
    sexo                CHAR(1),     -- M/F/I
    peso_gramas         SMALLINT,
    baixo_peso          BOOLEAN GENERATED ALWAYS AS (peso_gramas < 2500) STORED,
    muito_baixo_peso    BOOLEAN GENERATED ALWAYS AS (peso_gramas < 1500) STORED,
    apgar1              SMALLINT,
    apgar5              SMALLINT,
    anomalia_congenita  BOOLEAN,
    cod_anomalia        VARCHAR(5)   REFERENCES dim.cid10(codigo),
    -- Controle
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_nv_municipio_res ON saude.nascido_vivo (cod_municipio_res, ano);
CREATE INDEX idx_nv_ano ON saude.nascido_vivo (ano);
CREATE INDEX idx_nv_baixo_peso ON saude.nascido_vivo (baixo_peso, ano) WHERE baixo_peso = TRUE;
CREATE INDEX idx_nv_anomalia ON saude.nascido_vivo (anomalia_congenita, ano) WHERE anomalia_congenita = TRUE;

COMMENT ON TABLE saude.nascido_vivo IS 'SINASC — Nascidos Vivos. Fonte: DataSUS. ~2,5M registros/ano.';
COMMENT ON COLUMN saude.nascido_vivo.baixo_peso IS 'Calculado: peso < 2500g (SDG/UNICEF indicator)';

-- SIM — Óbitos Infantis (0-6 anos filtrados no ETL)
CREATE TABLE saude.obito_infantil (
    id                  BIGSERIAL    PRIMARY KEY,
    ano                 SMALLINT     NOT NULL,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    -- Localização
    cod_municipio_res   CHAR(6)      REFERENCES geo.municipio(cod_ibge_6),
    cod_municipio_ocor  CHAR(6)      REFERENCES geo.municipio(cod_ibge_6),
    -- Vítima
    idade_dias          SMALLINT,    -- idade em dias (para <1 ano)
    idade_meses         SMALLINT,    -- calculado: para visualização
    idade_anos          SMALLINT,    -- 0-6
    faixa_etaria        VARCHAR(20) GENERATED ALWAYS AS (
        CASE
            WHEN idade_dias IS NOT NULL AND idade_dias < 7   THEN 'neonatal_precoce'
            WHEN idade_dias IS NOT NULL AND idade_dias < 28  THEN 'neonatal_tardio'
            WHEN idade_dias IS NOT NULL AND idade_dias < 365 THEN 'pos_neonatal'
            WHEN idade_anos BETWEEN 1 AND 4                  THEN '1_4_anos'
            WHEN idade_anos IN (5, 6)                        THEN '5_6_anos'
            ELSE 'outro'
        END
    ) STORED,
    sexo                CHAR(1),
    raca_cor            SMALLINT     REFERENCES dim.raca_cor(codigo),
    -- Causa
    causa_basica        VARCHAR(5)   REFERENCES dim.cid10(codigo),
    causa_capitulo      CHAR(2),     -- gerado no ETL para agrupamento
    tipo_obito          SMALLINT,    -- 1=fetal 2=não-fetal
    -- Controle
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_oi_municipio ON saude.obito_infantil (cod_municipio_res, ano);
CREATE INDEX idx_oi_faixa ON saude.obito_infantil (faixa_etaria, ano);
CREATE INDEX idx_oi_causa ON saude.obito_infantil (causa_capitulo, ano);

COMMENT ON TABLE saude.obito_infantil IS 'SIM — Óbitos filtrados 0-6 anos. SDG 3.2.1 e 3.2.2.';

-- Agregado anual por município (para queries rápidas do portal)
CREATE TABLE saude.obito_infantil_municipio_ano (
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano                 SMALLINT     NOT NULL,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    total_obitos        INTEGER      NOT NULL DEFAULT 0,
    obitos_neonatal_precoce INTEGER  NOT NULL DEFAULT 0,
    obitos_neonatal_tardio  INTEGER  NOT NULL DEFAULT 0,
    obitos_pos_neonatal INTEGER      NOT NULL DEFAULT 0,
    obitos_1a4          INTEGER      NOT NULL DEFAULT 0,
    obitos_5a6          INTEGER      NOT NULL DEFAULT 0,
    nascidos_vivos      INTEGER,     -- do SINASC, para calcular taxa
    taxa_mortalidade_infantil NUMERIC(8,2),  -- por 1.000 NV
    taxa_mortalidade_5anos    NUMERIC(8,2),
    PRIMARY KEY (cod_municipio, ano)
);

COMMENT ON TABLE saude.obito_infantil_municipio_ano IS 'Pré-agregado para SDG 3.2.1 e 3.2.2 por município/ano';
