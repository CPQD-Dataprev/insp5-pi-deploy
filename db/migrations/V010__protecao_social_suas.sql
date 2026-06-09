-- db/migrations/V010__protecao_social_suas.sql
SET search_path = protecao_social, public;

-- CRAS — Atendimentos Mensais por Município (SUAS RMA)
CREATE TABLE protecao_social.cras_atendimento (
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano                 SMALLINT     NOT NULL,
    mes                 SMALLINT     NOT NULL CHECK (mes BETWEEN 1 AND 12),
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    total_familias_referencia   INTEGER,
    total_atendimentos          INTEGER,
    familias_com_crianca_0a6    INTEGER,
    visitas_domiciliares        INTEGER,
    grupos_realizados           INTEGER,
    PRIMARY KEY (cod_municipio, ano, mes)
);

-- CREAS — Atendimentos (violência, abuso)
CREATE TABLE protecao_social.creas_atendimento (
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano                 SMALLINT     NOT NULL,
    mes                 SMALLINT     NOT NULL CHECK (mes BETWEEN 1 AND 12),
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    total_atendimentos_paefi     INTEGER,
    criancas_adolescentes_vitima INTEGER,
    PRIMARY KEY (cod_municipio, ano, mes)
);

-- Cobertura SUAS por município/ano (Censo SUAS)
CREATE TABLE protecao_social.suas_municipio_ano (
    cod_municipio       CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano                 SMALLINT     NOT NULL,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    -- CRAS
    qtd_cras            SMALLINT,
    cras_tem_sala_crianca BOOLEAN,
    -- Conselho Tutelar
    tem_conselho_tutelar BOOLEAN,
    qtd_conselheiros_tutelares SMALLINT,
    -- CMDCA
    tem_cmdca           BOOLEAN,
    cmdca_ativo         BOOLEAN,
    -- Plano municipal de primeira infância
    tem_plano_primeira_infancia BOOLEAN,
    -- Acolhimento
    qtd_familias_acolhedoras INTEGER,
    qtd_abrigos_crianca  SMALLINT,
    PRIMARY KEY (cod_municipio, ano)
);

COMMENT ON TABLE protecao_social.suas_municipio_ano IS 'Censo SUAS + MUNIC 2023 Módulo Primeira Infância';

-- MUNIC Primeira Infância (módulo inédito 2023)
CREATE TABLE protecao_social.munic_primeira_infancia (
    cod_municipio       CHAR(6)      PRIMARY KEY REFERENCES geo.municipio(cod_ibge_6),
    ano_munic           SMALLINT     NOT NULL DEFAULT 2023,
    fonte_id            SMALLINT     NOT NULL REFERENCES dim.fonte_dado(id),
    -- Políticas municipais
    tem_lei_primeira_infancia    BOOLEAN,
    tem_secretaria_crianca       BOOLEAN,
    tem_coordenacao_infancia     BOOLEAN,
    tem_comite_intersetorial     BOOLEAN,
    -- Programas
    tem_programa_visita_domiciliar BOOLEAN,
    tem_programa_estimulacao_precoce BOOLEAN,
    tem_programa_nutricao_infantil BOOLEAN,
    -- Orçamento
    destina_orcamento_infancia   BOOLEAN,
    -- Registro de nascimento
    servico_registro_nascimento_maternidade BOOLEAN
);
