-- db/migrations/V014__indexes_performance.sql
SET search_path = public;

-- Índices adicionais para queries do portal (joinS frequentes)
CREATE INDEX IF NOT EXISTS idx_nascido_municipio_ano_sexo
    ON saude.nascido_vivo (cod_municipio_res, ano, sexo);

CREATE INDEX IF NOT EXISTS idx_nascido_raca_ano
    ON saude.nascido_vivo (raca_cor_mae, ano);

CREATE INDEX IF NOT EXISTS idx_obito_causa_capitulo
    ON saude.obito_infantil (causa_capitulo, ano, faixa_etaria);

CREATE INDEX IF NOT EXISTS idx_sisvan_raca_cor_ano
    ON nutricao.sisvan_crianca (raca_cor, ano, stunting);

CREATE INDEX IF NOT EXISTS idx_viva_raca_tipo
    ON violencia.notificacao_viva (raca_cor, tipo_violencia_id, ano);

CREATE INDEX IF NOT EXISTS idx_d100_uf_ano
    ON violencia.disque100 (uf_sigla, ano, semestre);

CREATE INDEX IF NOT EXISTS idx_freq_faixa_nivel
    ON educacao.frequencia_creche (faixa_etaria, nivel, ano);

-- Índice de texto para busca de município no portal
CREATE INDEX IF NOT EXISTS idx_municipio_search
    ON geo.municipio USING GIN (nome_norm gin_trgm_ops);

-- Estatísticas para o query planner
ANALYZE geo.municipio;
