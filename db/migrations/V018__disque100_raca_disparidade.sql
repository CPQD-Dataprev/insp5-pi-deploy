-- Migration V018: Disque 100 by race at municipality level
-- Updates disparidade_raca_municipio to include Disque 100 denúncias by race

-- 1. Aggregated Disque 100 by municipality + race
CREATE MATERIALIZED VIEW IF NOT EXISTS indicadores.disque100_raca_municipio AS
SELECT
  cod_municipio,
  raca_cor_vitima        AS raca_cor,
  COUNT(*)::int          AS total_denuncias,
  COUNT(*) FILTER (WHERE sexo_vitima = 'F')::int AS total_fem,
  COUNT(*) FILTER (WHERE sexo_vitima = 'M')::int AS total_masc,
  MAX(ano)               AS ultimo_ano
FROM violencia.disque100
WHERE raca_cor_vitima IS NOT NULL
  AND cod_municipio IS NOT NULL
GROUP BY cod_municipio, raca_cor_vitima;

CREATE UNIQUE INDEX ON indicadores.disque100_raca_municipio (cod_municipio, raca_cor);
CREATE INDEX ON indicadores.disque100_raca_municipio (raca_cor);

-- 2. Refresh disparidade_raca_municipio to add Disque 100 column
DROP MATERIALIZED VIEW IF EXISTS indicadores.disparidade_raca_municipio;

CREATE MATERIALIZED VIEW indicadores.disparidade_raca_municipio AS
WITH ultimo_ano_nv AS (SELECT MAX(ano) AS max FROM indicadores.nascido_vivo_raca_sexo),
     ultimo_ano_sv AS (SELECT MAX(ano) AS max FROM indicadores.sisvan_raca_sexo),
     ultimo_ano_vl AS (SELECT MAX(ano) AS max FROM indicadores.violencia_raca_sexo)
SELECT
  m.cod_ibge_6            AS cod_municipio,
  m.nome                  AS nome_municipio,
  m.uf_sigla,
  rc.codigo               AS raca_cor,
  rc.descricao            AS raca_descricao,
  -- SINASC
  nv.pct_prenatal_adequado,
  nv.pct_prematuridade,
  nv.pct_baixo_peso,
  nv.total                AS total_nascidos,
  -- SISVAN
  sv.pct_stunting,
  sv.pct_wasting,
  sv.pct_overweight,
  sv.total_avaliados,
  -- SINAN VIVA
  ROUND((vl.total_notif::numeric * 10000.0) / NULLIF(nv.total, 0)::numeric, 1) AS taxa_violencia_10k,
  vl.total_notif          AS total_violencia,
  -- Disque 100
  d100.total_denuncias    AS disque100_total,
  CASE WHEN (d100.total_fem + d100.total_masc) > 0
    THEN ROUND(100.0 * d100.total_fem / (d100.total_fem + d100.total_masc), 1)
  END                     AS disque100_pct_fem
FROM geo.municipio m
CROSS JOIN dim.raca_cor rc
LEFT JOIN indicadores.nascido_vivo_raca_sexo nv
  ON nv.cod_municipio = m.cod_ibge_6::bpchar
 AND nv.raca_cor = rc.codigo AND nv.sexo IS NULL
 AND nv.ano = (SELECT max FROM ultimo_ano_nv)
LEFT JOIN indicadores.sisvan_raca_sexo sv
  ON sv.cod_municipio = m.cod_ibge_6::bpchar
 AND sv.raca_cor = rc.codigo AND sv.sexo IS NULL
 AND sv.ano = (SELECT max FROM ultimo_ano_sv) AND sv.fase_vida_codigo = 3
LEFT JOIN indicadores.violencia_raca_sexo vl
  ON vl.cod_municipio = m.cod_ibge_6::bpchar
 AND vl.raca_cor = rc.codigo AND vl.sexo IS NULL
 AND vl.ano = (SELECT max FROM ultimo_ano_vl)
LEFT JOIN indicadores.disque100_raca_municipio d100
  ON d100.cod_municipio = m.cod_ibge_6::bpchar
 AND d100.raca_cor = rc.codigo
WHERE rc.codigo BETWEEN 1 AND 5
  AND (nv.total IS NOT NULL OR sv.total_avaliados IS NOT NULL
       OR vl.total_notif IS NOT NULL OR d100.total_denuncias IS NOT NULL);

CREATE INDEX ON indicadores.disparidade_raca_municipio (cod_municipio);
CREATE INDEX ON indicadores.disparidade_raca_municipio (cod_municipio, raca_cor);
