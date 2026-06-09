-- V000__init.sql
-- Script de inicialização executado primeiro
-- Garante que o banco está pronto para receber as migrations

\echo '============================================'
\echo 'Primeira Infância - Database Initialization'
\echo '============================================'
\echo ''

-- Verifica versão do PostgreSQL
SELECT version();

\echo ''
\echo '✓ PostgreSQL conectado com sucesso'
\echo ''
