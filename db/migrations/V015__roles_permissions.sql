-- db/migrations/V015__roles_permissions.sql
SET search_path = public;

-- Role somente leitura (portal web / API)
DO $$ BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'pi_readonly') THEN
        CREATE ROLE pi_readonly;
    END IF;
END $$;

GRANT CONNECT ON DATABASE primeira_infancia TO pi_readonly;
GRANT USAGE ON SCHEMA geo, dim, saude, nutricao, educacao, violencia,
               protecao_social, demografia, indicadores, portal TO pi_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA geo TO pi_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA dim TO pi_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA saude TO pi_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA nutricao TO pi_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA educacao TO pi_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA violencia TO pi_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA protecao_social TO pi_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA demografia TO pi_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA indicadores TO pi_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA portal TO pi_readonly;

-- Role ETL (escrita nos schemas de dados)
DO $$ BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'pi_etl') THEN
        CREATE ROLE pi_etl;
    END IF;
END $$;

GRANT CONNECT ON DATABASE primeira_infancia TO pi_etl;
GRANT USAGE ON SCHEMA geo, dim, saude, nutricao, educacao, violencia,
               protecao_social, demografia, indicadores, portal TO pi_etl;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA saude TO pi_etl;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA nutricao TO pi_etl;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA educacao TO pi_etl;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA violencia TO pi_etl;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA protecao_social TO pi_etl;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA demografia TO pi_etl;
GRANT SELECT ON ALL TABLES IN SCHEMA geo TO pi_etl;
GRANT SELECT ON ALL TABLES IN SCHEMA dim TO pi_etl;
-- Permite refresh de materialized views
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA portal TO pi_etl;
GRANT ALL ON ALL SEQUENCES IN SCHEMA saude TO pi_etl;
GRANT ALL ON ALL SEQUENCES IN SCHEMA nutricao TO pi_etl;
GRANT ALL ON ALL SEQUENCES IN SCHEMA violencia TO pi_etl;

-- Usuário de aplicação (portal)
DO $$ BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'pi_api') THEN
        CREATE ROLE pi_api WITH LOGIN PASSWORD 'pi_api_senha_2026';
    END IF;
END $$;
GRANT pi_readonly TO pi_api;
