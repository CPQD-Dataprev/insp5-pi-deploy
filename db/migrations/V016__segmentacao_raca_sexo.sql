-- V016: Segmentação por Raça/Cor e Sexo
-- Views materializadas para análises desagregadas por raça/cor e sexo/gênero
-- Fontes: SINASC, SIM, SIH, SISVAN, SINAN VIVA
-- Nota: dados de raça/cor e sexo já estão nas tabelas base; estas views
--       agregam para consultas eficientes na API.

-- ─────────────────────────────────────────────────────────────────────────────
-- 1. NASCIDOS VIVOS por raça da mãe e sexo do bebê (SINASC)
-- ─────────────────────────────────────────────────────────────────────────────
CREATE MATERIALIZED VIEW IF NOT EXISTS indicadores.nascido_vivo_raca_sexo AS
SELECT
    nv.cod_municipio_res              AS cod_municipio,
    nv.ano,
    nv.raca_cor_mae                   AS raca_cor,
    nv.sexo,
    COUNT(*)::int                     AS total,
    COUNT(*) FILTER (WHERE nv.semanas_gestacao < 37)::int  AS prematuros,
    COUNT(*) FILTER (WHERE nv.semanas_gestacao < 32)::int  AS muito_prematuros,
    COUNT(*) FILTER (WHERE nv.peso_gramas < 2500)::int     AS baixo_peso,
    COUNT(*) FILTER (WHERE nv.consultas_prenatal = 4)::int AS prenatal_adequado,
    COUNT(*) FILTER (WHERE nv.consultas_prenatal <> 9
                       AND nv.consultas_prenatal IS NOT NULL)::int AS prenatal_total_valido,
    ROUND(
        COUNT(*) FILTER (WHERE nv.consultas_prenatal = 4) * 100.0 /
        NULLIF(COUNT(*) FILTER (WHERE nv.consultas_prenatal <> 9
                                  AND nv.consultas_prenatal IS NOT NULL), 0)
    , 1) AS pct_prenatal_adequado,
    ROUND(
        COUNT(*) FILTER (WHERE nv.semanas_gestacao < 37) * 100.0 /
        NULLIF(COUNT(*), 0)
    , 1) AS pct_prematuridade,
    ROUND(
        COUNT(*) FILTER (WHERE nv.peso_gramas < 2500) * 100.0 /
        NULLIF(COUNT(*), 0)
    , 1) AS pct_baixo_peso
FROM saude.nascido_vivo nv
WHERE nv.raca_cor_mae IS NOT NULL
GROUP BY nv.cod_municipio_res, nv.ano, nv.raca_cor_mae, nv.sexo;

CREATE INDEX IF NOT EXISTS idx_nvrs_municipio_ano
    ON indicadores.nascido_vivo_raca_sexo (cod_municipio, ano);
CREATE INDEX IF NOT EXISTS idx_nvrs_raca_ano
    ON indicadores.nascido_vivo_raca_sexo (raca_cor, ano);

-- ─────────────────────────────────────────────────────────────────────────────
-- 2. ÓBITOS INFANTIS (0-6 anos) por raça/cor e sexo (SIM)
-- ─────────────────────────────────────────────────────────────────────────────
CREATE MATERIALIZED VIEW IF NOT EXISTS indicadores.obito_raca_sexo AS
SELECT
    oi.cod_municipio_res              AS cod_municipio,
    oi.ano,
    oi.raca_cor,
    oi.sexo,
    COUNT(*)::int                     AS total_obitos,
    COUNT(*) FILTER (WHERE oi.faixa_etaria = 'neonatal_precoce')::int  AS neonatais_precoces,
    COUNT(*) FILTER (WHERE oi.faixa_etaria = 'neonatal_tardio')::int   AS neonatais_tardios,
    COUNT(*) FILTER (WHERE oi.faixa_etaria IN ('neonatal_precoce','neonatal_tardio'))::int AS neonatais,
    COUNT(*) FILTER (WHERE oi.faixa_etaria = 'pos_neonatal')::int      AS pos_neonatais,
    COUNT(*) FILTER (WHERE oi.faixa_etaria IN ('1_4_anos','5_6_anos'))::int AS obitos_1a6anos
FROM saude.obito_infantil oi
WHERE oi.raca_cor IS NOT NULL
  AND oi.raca_cor <> 9          -- Excluir "Ignorada" das análises comparativas
GROUP BY oi.cod_municipio_res, oi.ano, oi.raca_cor, oi.sexo;

CREATE INDEX IF NOT EXISTS idx_ors_municipio_ano
    ON indicadores.obito_raca_sexo (cod_municipio, ano);
CREATE INDEX IF NOT EXISTS idx_ors_raca_ano
    ON indicadores.obito_raca_sexo (raca_cor, ano);

-- ─────────────────────────────────────────────────────────────────────────────
-- 3. INTERNAÇÕES INFANTIS (0-6 anos) por raça/cor e sexo (SIH)
--    Nota: sexo no SIH é SMALLINT (1=Masculino, 3=Feminino)
-- ─────────────────────────────────────────────────────────────────────────────
CREATE MATERIALIZED VIEW IF NOT EXISTS indicadores.internacao_raca_sexo AS
SELECT
    ii.cod_municipio_res              AS cod_municipio,
    ii.ano,
    ii.raca_cor,
    CASE
        WHEN ii.sexo = 1 THEN 'M'
        WHEN ii.sexo = 3 THEN 'F'
        ELSE NULL
    END::character(1)                AS sexo,
    ii.diag_capitulo,
    COUNT(*)::int                    AS total,
    COUNT(*) FILTER (WHERE ii.obito)::int AS obitos
FROM saude.internacao_infantil ii
WHERE ii.raca_cor IS NOT NULL
  AND ii.raca_cor <> 9
  AND ii.sexo IN (1, 3)
GROUP BY ii.cod_municipio_res, ii.ano, ii.raca_cor, ii.sexo, ii.diag_capitulo;

CREATE INDEX IF NOT EXISTS idx_irs_municipio_ano
    ON indicadores.internacao_raca_sexo (cod_municipio, ano);
CREATE INDEX IF NOT EXISTS idx_irs_raca_cid
    ON indicadores.internacao_raca_sexo (raca_cor, diag_capitulo, ano);

-- ─────────────────────────────────────────────────────────────────────────────
-- 4. ESTADO NUTRICIONAL por raça/cor e sexo (SISVAN)
--    Usa campos computed: stunting, wasting, overweight
-- ─────────────────────────────────────────────────────────────────────────────
CREATE MATERIALIZED VIEW IF NOT EXISTS indicadores.sisvan_raca_sexo AS
SELECT
    sc.cod_municipio,
    sc.ano,
    sc.raca_cor,
    sc.sexo,
    sc.fase_vida_codigo,
    COUNT(*)::int                    AS total_avaliados,
    COUNT(*) FILTER (WHERE sc.stunting)::int    AS n_stunting,
    COUNT(*) FILTER (WHERE sc.wasting)::int     AS n_wasting,
    COUNT(*) FILTER (WHERE sc.overweight)::int  AS n_overweight,
    ROUND(COUNT(*) FILTER (WHERE sc.stunting)  * 100.0 / NULLIF(COUNT(*),0), 1) AS pct_stunting,
    ROUND(COUNT(*) FILTER (WHERE sc.wasting)   * 100.0 / NULLIF(COUNT(*),0), 1) AS pct_wasting,
    ROUND(COUNT(*) FILTER (WHERE sc.overweight) * 100.0 / NULLIF(COUNT(*),0), 1) AS pct_overweight
FROM nutricao.sisvan_crianca sc
WHERE sc.raca_cor IS NOT NULL
  AND sc.fase_vida_codigo IN (1, 2, 3)
GROUP BY sc.cod_municipio, sc.ano, sc.raca_cor, sc.sexo, sc.fase_vida_codigo;

CREATE INDEX IF NOT EXISTS idx_srs_municipio_ano
    ON indicadores.sisvan_raca_sexo (cod_municipio, ano);
CREATE INDEX IF NOT EXISTS idx_srs_raca_ano
    ON indicadores.sisvan_raca_sexo (raca_cor, ano);

-- ─────────────────────────────────────────────────────────────────────────────
-- 5. VIOLÊNCIA (0-6 anos) por raça/cor e sexo (SINAN VIVA)
-- ─────────────────────────────────────────────────────────────────────────────
CREATE MATERIALIZED VIEW IF NOT EXISTS indicadores.violencia_raca_sexo AS
SELECT
    nv.cod_municipio_res              AS cod_municipio,
    nv.ano,
    nv.raca_cor,
    nv.sexo,
    COUNT(*)::int                     AS total_notif,
    COUNT(*) FILTER (WHERE nv.violencia_fisica)::int   AS fisica,
    COUNT(*) FILTER (WHERE nv.violencia_sexual)::int   AS sexual,
    COUNT(*) FILTER (WHERE nv.negligencia)::int        AS negligencia,
    COUNT(*) FILTER (WHERE nv.violencia_psicolog)::int AS psicologica,
    COUNT(*) FILTER (WHERE nv.trabalho_infantil)::int  AS trabalho_infantil
FROM violencia.notificacao_viva nv
WHERE nv.raca_cor IS NOT NULL
  AND nv.raca_cor <> 9
GROUP BY nv.cod_municipio_res, nv.ano, nv.raca_cor, nv.sexo;

CREATE INDEX IF NOT EXISTS idx_vrs_municipio_ano
    ON indicadores.violencia_raca_sexo (cod_municipio, ano);
CREATE INDEX IF NOT EXISTS idx_vrs_raca_ano
    ON indicadores.violencia_raca_sexo (raca_cor, ano);

-- ─────────────────────────────────────────────────────────────────────────────
-- 6. VIEW CONSOLIDADA: Disparidades por raça/cor (Brasil / UF / Município)
--    Mostra o indicador principal de cada eixo por raça, para o último ano
-- ─────────────────────────────────────────────────────────────────────────────
CREATE MATERIALIZED VIEW IF NOT EXISTS indicadores.disparidade_raca_municipio AS
WITH ultimo_ano_nv AS (SELECT MAX(ano) FROM indicadores.nascido_vivo_raca_sexo),
     ultimo_ano_sv AS (SELECT MAX(ano) FROM indicadores.sisvan_raca_sexo),
     ultimo_ano_vl AS (SELECT MAX(ano) FROM indicadores.violencia_raca_sexo)
SELECT
    m.cod_ibge_6          AS cod_municipio,
    m.nome                AS nome_municipio,
    m.uf_sigla,
    rc.codigo             AS raca_cor,
    rc.descricao          AS raca_descricao,
    -- Saúde: % pré-natal adequado
    nv.pct_prenatal_adequado,
    nv.pct_prematuridade,
    nv.pct_baixo_peso,
    nv.total              AS total_nascidos,
    -- Nutrição: stunting e wasting
    sv.pct_stunting,
    sv.pct_wasting,
    sv.pct_overweight,
    sv.total_avaliados,
    -- Violência: taxa por 10k nascidos
    ROUND(vl.total_notif * 10000.0 / NULLIF(nv.total, 0), 1) AS taxa_violencia_10k,
    vl.total_notif        AS total_violencia
FROM geo.municipio m
CROSS JOIN dim.raca_cor rc
LEFT JOIN indicadores.nascido_vivo_raca_sexo nv
    ON nv.cod_municipio = m.cod_ibge_6
    AND nv.raca_cor = rc.codigo
    AND nv.sexo IS NULL  -- total (sem filtro sexo)
    AND nv.ano = (SELECT * FROM ultimo_ano_nv)
LEFT JOIN indicadores.sisvan_raca_sexo sv
    ON sv.cod_municipio = m.cod_ibge_6
    AND sv.raca_cor = rc.codigo
    AND sv.sexo IS NULL
    AND sv.ano = (SELECT * FROM ultimo_ano_sv)
    AND sv.fase_vida_codigo = 3  -- 2-5 anos (mais representativo)
LEFT JOIN indicadores.violencia_raca_sexo vl
    ON vl.cod_municipio = m.cod_ibge_6
    AND vl.raca_cor = rc.codigo
    AND vl.sexo IS NULL
    AND vl.ano = (SELECT * FROM ultimo_ano_vl)
WHERE rc.codigo BETWEEN 1 AND 5  -- Excluir "Ignorada" (9)
  AND (nv.total IS NOT NULL OR sv.total_avaliados IS NOT NULL OR vl.total_notif IS NOT NULL);

CREATE INDEX IF NOT EXISTS idx_drm_municipio
    ON indicadores.disparidade_raca_municipio (cod_municipio);
CREATE INDEX IF NOT EXISTS idx_drm_raca
    ON indicadores.disparidade_raca_municipio (raca_cor);

COMMENT ON MATERIALIZED VIEW indicadores.nascido_vivo_raca_sexo IS
    'Nascidos vivos por raça/cor da mãe e sexo do bebê — SINASC. Inclui prematuridade, baixo peso e pré-natal adequado.';
COMMENT ON MATERIALIZED VIEW indicadores.obito_raca_sexo IS
    'Óbitos infantis (0-6 anos) por raça/cor e sexo — SIM. Inclui subdivisão por período neonatal.';
COMMENT ON MATERIALIZED VIEW indicadores.internacao_raca_sexo IS
    'Internações pediátricas (0-6 anos) por raça/cor e sexo (normalizado de SMALLINT) — SIH. Inclui óbito hospitalar.';
COMMENT ON MATERIALIZED VIEW indicadores.sisvan_raca_sexo IS
    'Estado nutricional (stunting, wasting, overweight) por raça/cor, sexo e fase de vida — SISVAN.';
COMMENT ON MATERIALIZED VIEW indicadores.violencia_raca_sexo IS
    'Notificações de violência doméstica (0-6 anos) por raça/cor e sexo — SINAN VIVA.';
COMMENT ON MATERIALIZED VIEW indicadores.disparidade_raca_municipio IS
    'Consolidado de disparidades raciais por município — indicadores-chave do último ano disponível de cada fonte.';
