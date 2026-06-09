-- db/migrations/V005__saude_estabelecimentos.sql
SET search_path = saude, public;

-- Tipo de estabelecimento (CNES)
CREATE TABLE saude.tipo_estabelecimento (
    codigo      SMALLINT     PRIMARY KEY,
    descricao   VARCHAR(80)  NOT NULL,
    relevante_infancia BOOLEAN NOT NULL DEFAULT FALSE
);

INSERT INTO saude.tipo_estabelecimento VALUES
    (1,  'Posto de Saúde', TRUE),
    (2,  'Centro de Saúde/UBS', TRUE),
    (4,  'Policlínica', TRUE),
    (5,  'Hospital Geral', TRUE),
    (7,  'Hospital Especializado', TRUE),
    (15, 'Unidade Mista', TRUE),
    (20, 'Pronto-Socorro Geral', TRUE),
    (21, 'Pronto-Socorro Especializado', TRUE),
    (36, 'Clínica/Centro de Especialidade', FALSE),
    (39, 'UPA 24h', TRUE),
    (61, 'Centro de Parto Normal / Casa Materna', TRUE),
    (71, 'Centro de Atenção Psicossocial', FALSE),
    (72, 'CAPS Infanto-Juvenil', TRUE),
    (83, 'Polo de Academia da Saúde', FALSE);

-- Estabelecimentos de Saúde (CNES)
CREATE TABLE saude.estabelecimento (
    cnes                VARCHAR(7)   PRIMARY KEY,
    nome                VARCHAR(100) NOT NULL,
    nome_norm           VARCHAR(100) GENERATED ALWAYS AS (public.immutable_unaccent(lower(nome))) STORED,
    tipo_codigo         SMALLINT     REFERENCES saude.tipo_estabelecimento(codigo),
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    natureza_juridica   VARCHAR(6),
    -- Flags de especialidade para primeira infância
    e_maternidade       BOOLEAN      NOT NULL DEFAULT FALSE,
    e_hospital_pediatrico BOOLEAN    NOT NULL DEFAULT FALSE,
    e_ubs               BOOLEAN      NOT NULL DEFAULT FALSE,
    e_cnes_maternidade  BOOLEAN      NOT NULL DEFAULT FALSE,
    tem_uti_neonatal    BOOLEAN      NOT NULL DEFAULT FALSE,
    tem_uti_pediatrica  BOOLEAN      NOT NULL DEFAULT FALSE,
    -- Localização
    lat                 NUMERIC(9,6),
    lon                 NUMERIC(9,6),
    -- Controle
    competencia         CHAR(6),     -- YYYYMM de referência
    ativo               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE TRIGGER set_timestamp BEFORE UPDATE ON saude.estabelecimento
    FOR EACH ROW EXECUTE FUNCTION public.trigger_set_timestamp();

CREATE INDEX idx_estab_municipio ON saude.estabelecimento (cod_municipio);
CREATE INDEX idx_estab_tipo ON saude.estabelecimento (tipo_codigo);
CREATE INDEX idx_estab_maternidade ON saude.estabelecimento (e_maternidade) WHERE e_maternidade = TRUE;
CREATE INDEX idx_estab_pediatrico ON saude.estabelecimento (e_hospital_pediatrico) WHERE e_hospital_pediatrico = TRUE;
CREATE INDEX idx_estab_nome_trgm ON saude.estabelecimento USING GIN (nome_norm gin_trgm_ops);

COMMENT ON TABLE saude.estabelecimento IS 'CNES — 478k estabelecimentos. Filtrado para maternidades/pediatria.';
