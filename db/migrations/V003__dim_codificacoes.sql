-- db/migrations/V003__dim_codificacoes.sql
SET search_path = dim, public;

-- CID-10 (Classificação Internacional de Doenças)
CREATE TABLE dim.cid10 (
    codigo      VARCHAR(5)   PRIMARY KEY,  -- ex: P07, J18.0
    descricao   VARCHAR(300) NOT NULL,
    capitulo    CHAR(2)      NOT NULL,     -- ex: P = perinatal
    grupo       VARCHAR(10),
    relevante_0a6 BOOLEAN    NOT NULL DEFAULT FALSE  -- flag para filtros rápidos
);

CREATE INDEX idx_cid10_capitulo ON dim.cid10 (capitulo);
CREATE INDEX idx_cid10_relevante ON dim.cid10 (relevante_0a6) WHERE relevante_0a6 = TRUE;

-- Pré-marcar capítulos relevantes para 0-6 anos via UPDATE após load:
-- P00-P96 (perinatal), Q00-Q99 (congênitas), J00-J99 (respiratório),
-- A00-A09 (intestinal), K00-K93 (digestivo), G00-G99 (nervoso)

-- Vacinas (PNI)
CREATE TABLE dim.vacina (
    codigo      VARCHAR(5)   PRIMARY KEY,  -- código PNI ex: '080'
    nome        VARCHAR(100) NOT NULL,
    nome_abrev  VARCHAR(30),
    alvo_0a6    BOOLEAN      NOT NULL DEFAULT FALSE,
    idade_alvo_meses_min SMALLINT,
    idade_alvo_meses_max SMALLINT
);

INSERT INTO dim.vacina (codigo, nome, nome_abrev, alvo_0a6, idade_alvo_meses_min, idade_alvo_meses_max) VALUES
    ('072', 'BCG', 'BCG', TRUE, 0, 1),
    ('099', 'Hepatite B (ao nascer)', 'HepB', TRUE, 0, 1),
    ('080', 'Pentavalente (DTP+Hib+HepB)', 'Penta', TRUE, 2, 6),
    ('074', 'Poliomielite (VIP/VOPb)', 'Polio', TRUE, 2, 72),
    ('012', 'Pneumocócica 10-valente', 'Pneumo10', TRUE, 2, 15),
    ('061', 'Rotavírus Humano (VORH)', 'Rota', TRUE, 2, 8),
    ('053', 'Meningocócica C', 'Meningo C', TRUE, 3, 15),
    ('021', 'Tríplice Viral D1 (SRC)', 'SRC-D1', TRUE, 12, 15),
    ('098', 'Tríplice Viral D2 (SRC)', 'SRC-D2', TRUE, 15, 24),
    ('096', 'Hepatite A', 'HepA', TRUE, 12, 24),
    ('006', 'Febre Amarela', 'FA', TRUE, 9, 72);

-- Raça/Cor (padrão IBGE/DATASUS)
CREATE TABLE dim.raca_cor (
    codigo      SMALLINT     PRIMARY KEY,
    descricao   VARCHAR(30)  NOT NULL
);

INSERT INTO dim.raca_cor VALUES
    (1, 'Branca'), (2, 'Preta'), (3, 'Amarela'),
    (4, 'Parda'), (5, 'Indígena'), (9, 'Ignorada');

-- Escolaridade (padrão DATASUS/IBGE)
CREATE TABLE dim.escolaridade (
    codigo      SMALLINT     PRIMARY KEY,
    descricao   VARCHAR(80)  NOT NULL,
    anos_min    SMALLINT,
    anos_max    SMALLINT
);

INSERT INTO dim.escolaridade VALUES
    (0, 'Sem escolaridade', 0, 0),
    (1, 'Fundamental I incompleto', 1, 4),
    (2, 'Fundamental I completo', 4, 4),
    (3, 'Fundamental II incompleto', 5, 7),
    (4, 'Fundamental II completo', 8, 8),
    (5, 'Médio incompleto', 9, 11),
    (6, 'Médio completo', 12, 12),
    (7, 'Superior incompleto', 13, 15),
    (8, 'Superior completo', 16, NULL),
    (9, 'Ignorada', NULL, NULL);

-- Tipo de parto
CREATE TABLE dim.tipo_parto (
    codigo      SMALLINT     PRIMARY KEY,
    descricao   VARCHAR(40)  NOT NULL
);

INSERT INTO dim.tipo_parto VALUES
    (1, 'Vaginal'), (2, 'Cesáreo'), (9, 'Ignorado');

-- Fase de vida (SISVAN)
CREATE TABLE dim.fase_vida (
    codigo      SMALLINT     PRIMARY KEY,
    descricao   VARCHAR(50)  NOT NULL,
    idade_min_meses SMALLINT,
    idade_max_meses SMALLINT
);

INSERT INTO dim.fase_vida VALUES
    (1, 'Menor de 6 meses',   0,   5),
    (2, 'Entre 6 meses e 2 anos', 6, 23),
    (3, 'Entre 2 anos e 5 anos',  24, 59),
    (4, 'Entre 5 e 10 anos',  60, 119),
    (5, 'Adolescente',        120, 227),
    (6, 'Adulto',             228, 719),
    (7, 'Idoso',              720, NULL);

-- Tipo de violência (SINAN/VIVA)
CREATE TABLE dim.tipo_violencia (
    codigo      SMALLINT     PRIMARY KEY,
    descricao   VARCHAR(80)  NOT NULL,
    categoria   VARCHAR(30)  -- física, sexual, psicológica, negligência
);

INSERT INTO dim.tipo_violencia VALUES
    (1,  'Física',              'física'),
    (2,  'Psicológica/Moral',   'psicológica'),
    (3,  'Tortura',             'física'),
    (4,  'Sexual',              'sexual'),
    (5,  'Tráfico de Pessoas',  'exploração'),
    (6,  'Trabalho Infantil',   'exploração'),
    (7,  'Financeira/Econômica','financeira'),
    (8,  'Negligência/Abandono','negligência'),
    (9,  'Infanticídio',        'letal'),
    (10, 'Outros',              'outros');

-- Fonte de dado (rastreabilidade)
CREATE TABLE dim.fonte_dado (
    id          SMALLSERIAL  PRIMARY KEY,
    sigla       VARCHAR(20)  NOT NULL UNIQUE,
    nome        VARCHAR(100) NOT NULL,
    orgao       VARCHAR(60),
    url         TEXT,
    periodicidade VARCHAR(30)
);

INSERT INTO dim.fonte_dado (sigla, nome, orgao, periodicidade) VALUES
    ('SINASC',       'Sistema de Informações sobre Nascidos Vivos',           'DataSUS/MS',    'anual'),
    ('SIM',          'Sistema de Informações sobre Mortalidade',               'DataSUS/MS',    'anual'),
    ('CNES',         'Cadastro Nacional de Estabelecimentos de Saúde',         'DataSUS/MS',    'mensal'),
    ('PNI',          'Programa Nacional de Imunizações',                       'DataSUS/MS',    'anual'),
    ('SIH',          'Sistema de Informações Hospitalares',                    'DataSUS/MS',    'mensal'),
    ('SISVAN',       'Sistema de Vigilância Alimentar e Nutricional',          'DataSUS/MS',    'anual'),
    ('SINAN_VIVA',   'SINAN — Violência Doméstica/Sexual',                     'DataSUS/MS',    'anual'),
    ('CENSO_ESC',    'Censo Escolar da Educação Básica',                       'INEP/MEC',      'anual'),
    ('CENSO_DEM',    'Censo Demográfico',                                       'IBGE',          'decenal'),
    ('PNAD',         'Pesquisa Nacional por Amostra de Domicílios Contínua',   'IBGE',          'anual'),
    ('POF',          'Pesquisa de Orçamentos Familiares',                      'IBGE',          'quinquenal'),
    ('REG_CIVIL',    'Estatísticas do Registro Civil',                         'IBGE',          'anual'),
    ('DISQUE100',    'Disque Direitos Humanos — Criança e Adolescente',        'MDHC',          'semestral'),
    ('ATLAS_VIO',    'Atlas da Violência',                                     'IPEA/FBSP',     'anual'),
    ('SINESP',       'Sistema Nacional de Estatísticas de Segurança Pública', 'MJSP',          'anual'),
    ('CADUNICO',     'Cadastro Único para Programas Sociais',                  'MDS',           'mensal'),
    ('SUAS_RMA',     'Rede de Socioassistência — SUAS',                        'MDS',           'anual'),
    ('MUNIC',        'Pesquisa de Informações Básicas Municipais',             'IBGE',          'anual'),
    ('SISAB',        'Sistema de Informação em Saúde para a Atenção Básica',  'MS',            'quadrimestral'),
    ('RIPSA',        'Rede Interagencial de Informações para a Saúde',        'MS/OPAS',       'anual');
