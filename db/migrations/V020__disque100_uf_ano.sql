-- V020: Tabela de série estadual completa do Disque 100 (2011-2025)
-- Combina dados históricos agregados (2011-2019, arquivo MDH) com
-- microdados (2023-2025, Ouvidoria Nacional de Direitos Humanos)
-- Período 2020-2022 não publicado pelo MDH em dados abertos.

CREATE TABLE IF NOT EXISTS violencia.disque100_uf_ano (
    uf_sigla    CHAR(2)      NOT NULL REFERENCES geo.uf(sigla),
    ano         SMALLINT     NOT NULL,
    total_denuncias INTEGER  NOT NULL,
    fonte       VARCHAR(50)  DEFAULT 'Disque 100 / MDH',
    PRIMARY KEY (uf_sigla, ano)
);

COMMENT ON TABLE violencia.disque100_uf_ano IS
'Série estadual completa Disque 100: 2011-2019 (arquivo MDH agregado) + 2023-2025 (microdados ONDH).
 Carga: etl/load_disque100_municipio.py agrega automaticamente 2023+ a partir de violencia.disque100.
 Histórico 2011-2019: parseado de sipia/disque100_criancas/criancas_denuncias_uf_mes_2011_2019.csv.
 Gap 2020-2022: dados não publicados pelo MDH em formato aberto.';

CREATE INDEX IF NOT EXISTS idx_d100_uf_ano_ano ON violencia.disque100_uf_ano (ano);
