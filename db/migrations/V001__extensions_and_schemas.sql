-- db/migrations/V001__extensions_and_schemas.sql
SET search_path = public;

-- Extensões (sempre em public)
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE EXTENSION IF NOT EXISTS unaccent;
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

-- Schemas por domínio
CREATE SCHEMA IF NOT EXISTS geo;
CREATE SCHEMA IF NOT EXISTS dim;
CREATE SCHEMA IF NOT EXISTS saude;
CREATE SCHEMA IF NOT EXISTS nutricao;
CREATE SCHEMA IF NOT EXISTS educacao;
CREATE SCHEMA IF NOT EXISTS violencia;
CREATE SCHEMA IF NOT EXISTS protecao_social;
CREATE SCHEMA IF NOT EXISTS demografia;
CREATE SCHEMA IF NOT EXISTS indicadores;
CREATE SCHEMA IF NOT EXISTS portal;

COMMENT ON SCHEMA geo IS 'Dimensão geográfica: municípios, UFs, regiões';
COMMENT ON SCHEMA dim IS 'Dimensões compartilhadas: CID-10, vacinas, raça/cor, escolaridade';
COMMENT ON SCHEMA saude IS 'SINASC, SIM, CNES, PNI, SIH, SISAB';
COMMENT ON SCHEMA nutricao IS 'SISVAN, POF, ENANI';
COMMENT ON SCHEMA educacao IS 'Censo Escolar INEP, MUNIC educação';
COMMENT ON SCHEMA violencia IS 'SINAN/VIVA, Disque 100, Atlas da Violência, SINESP';
COMMENT ON SCHEMA protecao_social IS 'CadÚnico, SUAS, CRAS, CREAS';
COMMENT ON SCHEMA demografia IS 'Censo Demográfico 2022, Registro Civil IBGE, PNAD';
COMMENT ON SCHEMA indicadores IS 'Views calculadas: SDG, UNICEF, PNE';
COMMENT ON SCHEMA portal IS 'Views materializadas para o portal web';

-- Trigger genérico de updated_at (reutilizado em todas as tabelas)
CREATE OR REPLACE FUNCTION public.trigger_set_timestamp()
RETURNS TRIGGER AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$ LANGUAGE plpgsql;

-- Função de hash para IDs externos (evita duplicatas no ETL)
CREATE OR REPLACE FUNCTION public.stable_hash(input TEXT)
RETURNS UUID AS $$
BEGIN RETURN gen_random_uuid(); END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- Função imutável para unaccent (necessária para colunas GENERATED)
CREATE OR REPLACE FUNCTION public.immutable_unaccent(text)
RETURNS text AS $$
BEGIN
  RETURN unaccent($1);
END;
$$ LANGUAGE plpgsql IMMUTABLE STRICT;
