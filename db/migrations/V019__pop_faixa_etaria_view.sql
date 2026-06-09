-- V019: View de população por faixa etária para denominadores dos indicadores
-- Fonte: Censo Demográfico 2022 (IBGE SIDRA tabela 9514) carregado em demografia.populacao_municipio
-- Usado como denominador em TODOS os cálculos de proporção e taxa por território

CREATE SCHEMA IF NOT EXISTS indicadores;

-- View materializada para performance (JOIN frequente com queries de indicadores)
CREATE MATERIALIZED VIEW IF NOT EXISTS indicadores.pop_faixa_etaria AS
SELECT
  dp.cod_municipio,
  m.uf_sigla,
  SUM(dp.total) FILTER (WHERE dp.idade_anos BETWEEN 0 AND 5) AS pop_0a5,
  SUM(dp.total) FILTER (WHERE dp.idade_anos BETWEEN 0 AND 3) AS pop_0a3,
  SUM(dp.total) FILTER (WHERE dp.idade_anos IN (4, 5)) AS pop_4a5,
  SUM(dp.total) FILTER (WHERE dp.idade_anos BETWEEN 0 AND 6) AS pop_0a6
FROM demografia.populacao_municipio dp
JOIN geo.municipio m ON m.cod_ibge_6 = dp.cod_municipio
WHERE dp.sexo = 'T' AND dp.ano_censo = 2022
GROUP BY dp.cod_municipio, m.uf_sigla;

-- Índices para JOIN rápido
CREATE UNIQUE INDEX IF NOT EXISTS idx_pop_faixa_cod ON indicadores.pop_faixa_etaria (cod_municipio);
CREATE INDEX IF NOT EXISTS idx_pop_faixa_uf ON indicadores.pop_faixa_etaria (uf_sigla);

-- Comentários
COMMENT ON MATERIALIZED VIEW indicadores.pop_faixa_etaria IS 'População por faixa etária (Censo 2022) para denominadores de indicadores';
COMMENT ON COLUMN indicadores.pop_faixa_etaria.pop_0a5 IS 'Crianças 0–5 anos (denominador para taxas por 100 mil)';
COMMENT ON COLUMN indicadores.pop_faixa_etaria.pop_0a3 IS 'Crianças 0–3 anos (denominador creche)';
COMMENT ON COLUMN indicadores.pop_faixa_etaria.pop_4a5 IS 'Crianças 4–5 anos (denominador pré-escola)';
COMMENT ON COLUMN indicadores.pop_faixa_etaria.pop_0a6 IS 'Crianças 0–6 anos (denominador geral primeira infância)';

-- Totais por UF para queries estaduais
CREATE MATERIALIZED VIEW IF NOT EXISTS indicadores.pop_faixa_etaria_uf AS
SELECT
  uf_sigla,
  SUM(pop_0a5) AS pop_0a5,
  SUM(pop_0a3) AS pop_0a3,
  SUM(pop_4a5) AS pop_4a5,
  SUM(pop_0a6) AS pop_0a6
FROM indicadores.pop_faixa_etaria
GROUP BY uf_sigla;

CREATE UNIQUE INDEX IF NOT EXISTS idx_pop_faixa_uf_sigla ON indicadores.pop_faixa_etaria_uf (uf_sigla);

-- Total Brasil para queries nacionais
CREATE MATERIALIZED VIEW IF NOT EXISTS indicadores.pop_faixa_etaria_br AS
SELECT
  SUM(pop_0a5) AS pop_0a5,
  SUM(pop_0a3) AS pop_0a3,
  SUM(pop_4a5) AS pop_4a5,
  SUM(pop_0a6) AS pop_0a6
FROM indicadores.pop_faixa_etaria;
