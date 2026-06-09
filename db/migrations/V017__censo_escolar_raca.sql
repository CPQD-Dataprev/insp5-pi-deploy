-- Migration V017: Race/color disaggregated data for Censo Escolar
-- Stores estimated enrollment by race for creche and pré-escola
-- Race codes: 1=Branca, 2=Preta, 3=Amarela, 4=Parda, 5=Indígena, 9=Não declarada

CREATE TABLE IF NOT EXISTS educacao.censo_escolar_raca_municipio_ano (
    cod_municipio   CHAR(6)      NOT NULL REFERENCES geo.municipio(cod_ibge_6),
    ano             SMALLINT     NOT NULL,
    raca_cor        SMALLINT     NOT NULL,  -- 1=Branca,2=Preta,3=Amarela,4=Parda,5=Indígena,9=ND
    etapa           VARCHAR(12)  NOT NULL,  -- 'creche' | 'pre_escola'
    total_matriculas INTEGER     NOT NULL DEFAULT 0,
    PRIMARY KEY (cod_municipio, ano, raca_cor, etapa)
);

COMMENT ON TABLE educacao.censo_escolar_raca_municipio_ano IS
  'Matrículas estimadas por raça/cor e etapa (creche, pré-escola) via imputação proporcional do Censo Escolar. '
  'A raça da etapa é estimada aplicando a proporção racial do total BAS de cada escola às matrículas por etapa.';

CREATE INDEX IF NOT EXISTS idx_cera_mun_ano ON educacao.censo_escolar_raca_municipio_ano(cod_municipio, ano);
CREATE INDEX IF NOT EXISTS idx_cera_raca ON educacao.censo_escolar_raca_municipio_ano(raca_cor);
