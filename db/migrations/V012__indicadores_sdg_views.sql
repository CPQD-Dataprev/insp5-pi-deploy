-- db/migrations/V012__indicadores_sdg_views.sql
SET search_path = indicadores, public;

-- View: Painel SDG por município/ano
CREATE OR REPLACE VIEW indicadores.sdg_municipio_ano AS
SELECT
    m.cod_ibge_6                           AS cod_municipio,
    m.nome                                 AS municipio,
    m.uf_sigla,
    m.regiao_id,
    -- Ano base: usar os dados mais recentes disponíveis
    coalesce(oi.ano, nv_agg.ano)           AS ano,
    -- SDG 3.2.1 — Taxa mortalidade <5 anos (por 1.000 NV)
    oi.taxa_mortalidade_5anos              AS sdg_3_2_1_tx_mort_5anos,
    -- SDG 3.2.2 — Taxa mortalidade neonatal
    CASE WHEN nv_agg.total_nv > 0
         THEN ROUND((oi.obitos_neonatal_precoce + oi.obitos_neonatal_tardio)::NUMERIC
                    / nv_agg.total_nv * 1000, 2)
         ELSE NULL END                     AS sdg_3_2_2_tx_mort_neonatal,
    -- SDG 2.2.1 — Stunting (<5 anos)
    sma.pct_stunting                       AS sdg_2_2_1_stunting_pct,
    -- SDG 2.2.2 — Wasting
    sma.pct_wasting                        AS sdg_2_2_2_wasting_pct,
    -- SDG 2.2.2 — Overweight
    sma.pct_overweight                     AS sdg_2_2_2_overweight_pct,
    -- SDG 4.2.1 — Frequência creche 0-3
    fc_03.proporcao_pct                    AS sdg_4_2_1_creche_0_3_pct,
    -- SDG 4.2.1 — Frequência pré-escola 4-5
    fc_45.proporcao_pct                    AS sdg_4_2_1_preescola_4_5_pct,
    -- SDG 16.9.1 — Registro de nascimento
    rn.pct_com_registro                    AS sdg_16_9_1_registro_nasc_pct,
    -- SDG 3.b.1 — Cobertura tríplice viral
    cv.cobertura_pct                       AS sdg_3_b_1_vacina_src_pct,
    -- Baixo peso ao nascer (UNICEF)
    nv_agg.pct_baixo_peso                  AS unicef_baixo_peso_pct,
    -- PNE Meta 1
    CASE WHEN fc_03.proporcao_pct >= 50 THEN TRUE ELSE FALSE END AS pne_meta1_creche_atingida,
    CASE WHEN fc_45.proporcao_pct >= 95 THEN TRUE ELSE FALSE END AS pne_meta1_preescola_atingida
FROM geo.municipio m
LEFT JOIN saude.obito_infantil_municipio_ano oi
    ON oi.cod_municipio = m.cod_ibge_6 AND oi.ano = 2023
LEFT JOIN (
    SELECT cod_municipio_res AS cod_municipio,
           ano,
           COUNT(*) AS total_nv,
           ROUND(SUM(CASE WHEN baixo_peso THEN 1 ELSE 0 END)::NUMERIC / COUNT(*) * 100, 2) AS pct_baixo_peso
    FROM saude.nascido_vivo
    WHERE ano = 2023
    GROUP BY cod_municipio_res, ano
) nv_agg ON nv_agg.cod_municipio = m.cod_ibge_6
LEFT JOIN (
    SELECT cod_municipio,
           ano,
           ROUND(AVG(pct_stunting), 2)   AS pct_stunting,
           ROUND(AVG(pct_wasting), 2)    AS pct_wasting,
           ROUND(AVG(pct_overweight), 2) AS pct_overweight
    FROM nutricao.sisvan_municipio_ano
    WHERE ano = 2023 AND fase_vida_codigo IN (2, 3)
    GROUP BY cod_municipio, ano
) sma ON sma.cod_municipio = m.cod_ibge_6
LEFT JOIN educacao.frequencia_creche fc_03
    ON fc_03.cod_municipio = m.cod_ibge_6 AND fc_03.faixa_etaria = '0_3' AND fc_03.frequenta = TRUE AND fc_03.ano = 2022
LEFT JOIN educacao.frequencia_creche fc_45
    ON fc_45.cod_municipio = m.cod_ibge_6 AND fc_45.faixa_etaria = '4_5' AND fc_45.frequenta = TRUE AND fc_45.ano = 2022
LEFT JOIN demografia.registro_nascimento_municipio rn
    ON rn.cod_municipio = m.cod_ibge_6 AND rn.ano = 2022
LEFT JOIN saude.cobertura_vacinal cv
    ON cv.cod_municipio = m.cod_ibge_6 AND cv.ano = 2019 AND cv.cod_vacina = '021';

COMMENT ON VIEW indicadores.sdg_municipio_ano IS 'Painel SDG/UNICEF/PNE completo por município — todos os indicadores de primeira infância';

-- View: Ranking nacional por indicador
CREATE OR REPLACE VIEW indicadores.ranking_municipios AS
SELECT
    cod_municipio,
    municipio,
    uf_sigla,
    ano,
    sdg_3_2_1_tx_mort_5anos,
    RANK() OVER (PARTITION BY ano ORDER BY sdg_3_2_1_tx_mort_5anos ASC NULLS LAST) AS rank_mort_5anos,
    sdg_2_2_1_stunting_pct,
    RANK() OVER (PARTITION BY ano ORDER BY sdg_2_2_1_stunting_pct ASC NULLS LAST)  AS rank_stunting,
    sdg_4_2_1_creche_0_3_pct,
    RANK() OVER (PARTITION BY ano ORDER BY sdg_4_2_1_creche_0_3_pct DESC NULLS LAST) AS rank_creche,
    sdg_3_b_1_vacina_src_pct,
    RANK() OVER (PARTITION BY ano ORDER BY sdg_3_b_1_vacina_src_pct DESC NULLS LAST) AS rank_vacina
FROM indicadores.sdg_municipio_ano
WHERE ano IS NOT NULL;
