-- db/migrations/V013__materialized_views_portal.sql
SET search_path = portal, public;

-- Portal: mapa de calor de mortalidade infantil
CREATE MATERIALIZED VIEW portal.mapa_mortalidade_infantil AS
SELECT
    m.cod_ibge_6        AS cod_municipio,
    m.cod_ibge          AS cod_municipio_7,
    m.nome,
    m.uf_sigla,
    m.regiao_id,
    m.lat, m.lon,
    oi.ano,
    oi.total_obitos,
    oi.obitos_neonatal_precoce + oi.obitos_neonatal_tardio AS obitos_neonatal,
    oi.taxa_mortalidade_infantil,
    oi.taxa_mortalidade_5anos,
    NTILE(5) OVER (ORDER BY oi.taxa_mortalidade_infantil NULLS LAST) AS quintil_mortalidade
FROM geo.municipio m
LEFT JOIN saude.obito_infantil_municipio_ano oi ON oi.cod_municipio = m.cod_ibge_6
WITH NO DATA;

CREATE UNIQUE INDEX ON portal.mapa_mortalidade_infantil (cod_municipio, ano);
CREATE INDEX ON portal.mapa_mortalidade_infantil (uf_sigla, ano);

-- Portal: cobertura creche por município
CREATE MATERIALIZED VIEW portal.mapa_cobertura_creche AS
SELECT
    m.cod_ibge_6, m.nome, m.uf_sigla, m.regiao_id, m.lat, m.lon,
    fc.ano,
    fc.proporcao_pct                    AS cobertura_creche_0_3_pct,
    CASE WHEN fc.proporcao_pct >= 50 THEN 'acima_meta' ELSE 'abaixo_meta' END AS status_pne,
    NTILE(5) OVER (ORDER BY fc.proporcao_pct DESC NULLS LAST) AS quintil_cobertura
FROM geo.municipio m
LEFT JOIN educacao.frequencia_creche fc
    ON fc.cod_municipio = m.cod_ibge_6 AND fc.faixa_etaria = '0_3' AND fc.frequenta = TRUE
WITH NO DATA;

CREATE UNIQUE INDEX ON portal.mapa_cobertura_creche (cod_ibge_6, ano);

-- Portal: nutrição — stunting por município
CREATE MATERIALIZED VIEW portal.mapa_nutricao AS
SELECT
    m.cod_ibge_6, m.nome, m.uf_sigla, m.regiao_id, m.lat, m.lon,
    sma.ano,
    SUM(sma.total_avaliados)            AS total_avaliados,
    AVG(sma.pct_stunting)               AS pct_stunting,
    AVG(sma.pct_wasting)                AS pct_wasting,
    AVG(sma.pct_overweight)             AS pct_overweight,
    NTILE(5) OVER (ORDER BY AVG(sma.pct_stunting) ASC NULLS LAST) AS quintil_stunting
FROM geo.municipio m
LEFT JOIN nutricao.sisvan_municipio_ano sma ON sma.cod_municipio = m.cod_ibge_6
GROUP BY m.cod_ibge_6, m.nome, m.uf_sigla, m.regiao_id, m.lat, m.lon, sma.ano
WITH NO DATA;

CREATE UNIQUE INDEX ON portal.mapa_nutricao (cod_ibge_6, ano);

-- Portal: cobertura vacinal
CREATE MATERIALIZED VIEW portal.mapa_vacinal AS
SELECT
    m.cod_ibge_6, m.nome, m.uf_sigla, m.regiao_id, m.lat, m.lon,
    cv.ano,
    cv.cod_vacina,
    v.nome_abrev AS vacina,
    cv.cobertura_pct,
    cv.atingiu_meta,
    NTILE(5) OVER (PARTITION BY cv.cod_vacina, cv.ano ORDER BY cv.cobertura_pct DESC NULLS LAST) AS quintil_cobertura
FROM geo.municipio m
JOIN saude.cobertura_vacinal cv ON cv.cod_municipio = m.cod_ibge_6
JOIN dim.vacina v ON v.codigo = cv.cod_vacina AND v.alvo_0a6 = TRUE
WITH NO DATA;

CREATE UNIQUE INDEX ON portal.mapa_vacinal (cod_ibge_6, ano, cod_vacina);

-- Portal: violência contra criança
CREATE MATERIALIZED VIEW portal.mapa_violencia AS
SELECT
    m.cod_ibge_6, m.nome, m.uf_sigla, m.regiao_id, m.lat, m.lon,
    vma.ano,
    vma.total_notif_viva,
    vma.notif_sexual,
    vma.notif_negligencia,
    vma.total_disque100,
    NTILE(5) OVER (ORDER BY vma.total_notif_viva DESC NULLS LAST) AS quintil_violencia
FROM geo.municipio m
LEFT JOIN violencia.violencia_municipio_ano vma ON vma.cod_municipio = m.cod_ibge_6
WITH NO DATA;

CREATE UNIQUE INDEX ON portal.mapa_violencia (cod_ibge_6, ano);

-- Portal: painel municipal completo (usado na página de detalhe do município)
CREATE MATERIALIZED VIEW portal.painel_municipio AS
SELECT
    sdg.*,
    m.populacao_2022,
    m.populacao_0a6_2022,
    m.lat, m.lon,
    -- Contexto socioeconômico
    p.tem_lei_primeira_infancia,
    p.tem_programa_visita_domiciliar,
    p.tem_programa_estimulacao_precoce,
    -- CRAS
    suas.qtd_cras,
    suas.tem_conselho_tutelar,
    suas.tem_plano_primeira_infancia
FROM indicadores.sdg_municipio_ano sdg
JOIN geo.municipio m ON m.cod_ibge_6 = sdg.cod_municipio
LEFT JOIN protecao_social.munic_primeira_infancia p ON p.cod_municipio = sdg.cod_municipio
LEFT JOIN protecao_social.suas_municipio_ano suas ON suas.cod_municipio = sdg.cod_municipio AND suas.ano = sdg.ano
WITH NO DATA;

CREATE UNIQUE INDEX ON portal.painel_municipio (cod_municipio, ano);
