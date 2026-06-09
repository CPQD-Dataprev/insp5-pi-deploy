# C4 — Nível 1: Contexto do Sistema

> Visão de alto nível: quem usa o sistema e com quais sistemas externos ele interage.

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'primaryColor': '#1e3a5f', 'primaryTextColor': '#fff'}}}%%
C4Context
  title Observatório da Primeira Infância — Contexto do Sistema

  Person(gestor, "Gestor Público", "Analisa indicadores e monitora políticas de primeira infância nos municípios")
  Person(pesquisador, "Pesquisador / Analista", "Consulta séries históricas, exporta dados e faz análises comparativas")
  Person(cidadao, "Cidadão / Imprensa", "Acessa indicadores públicos sobre saúde, educação e proteção social de crianças")

  System(obs, "Observatório da Primeira Infância", "Plataforma de monitoramento de 13 indicadores para crianças 0–6 anos nos 5.570 municípios brasileiros. 4 eixos: Saúde · Educação · Direitos · Dignidade")

  System_Ext(datasus, "DATASUS / MS", "SINASC (nascimentos) · SIM (óbitos) · SIH (internações) · PNI (vacinação) · SINAN VIVA (violência)")
  System_Ext(inep, "INEP / MEC", "Censo Escolar — matrículas creche e pré-escola 2015–2024")
  System_Ext(ibge, "IBGE", "Censo Demográfico 2022 (denominadores) · API GeoJSON municípios")
  System_Ext(mdhc, "MDHC / Ouvidoria", "Disque 100 — denúncias de violação de direitos 2011–2025")
  System_Ext(transp, "Portal da Transparência / MDS", "Bolsa Família (NBF) · BPC — beneficiários 2015–2024")
  System_Ext(llm, "LLM / IA", "AWS Bedrock · OpenAI · Anthropic · Ollama (local)\nChat em linguagem natural com o banco de dados")

  Rel(gestor, obs, "Monitora indicadores municipais e estaduais", "HTTPS")
  Rel(pesquisador, obs, "Consulta dados e exporta relatórios", "HTTPS")
  Rel(cidadao, obs, "Acessa painel público", "HTTPS")

  Rel(obs, datasus, "ETL anual (Python/PySUS)", "HTTP/FTP")
  Rel(obs, inep, "ETL anual (Python)", "HTTP")
  Rel(obs, ibge, "Denominadores populacionais · GeoJSON", "HTTP/REST")
  Rel(obs, mdhc, "ETL semestral (Python)", "HTTP")
  Rel(obs, transp, "ETL mensal (Python)", "HTTP")
  Rel(obs, llm, "Chat IA — Converse com os Dados", "HTTPS/SSE")

  UpdateLayoutConfig($c4ShapeInRow="3", $c4BoundaryInRow="2")
```

## Resumo dos Atores

| Ator | Tipo | Interação |
|------|------|-----------|
| Gestor Público | Usuário primário | Monitora indicadores, compara municípios |
| Pesquisador | Usuário avançado | Exporta dados, analisa séries históricas |
| Cidadão/Imprensa | Usuário público | Consulta painel de indicadores |
| DATASUS | Sistema externo | Fonte de dados de saúde (ETL anual) |
| INEP | Sistema externo | Fonte de dados de educação (ETL anual) |
| IBGE | Sistema externo | Denominadores populacionais + GeoJSON |
| MDHC | Sistema externo | Fonte de denúncias Disque 100 |
| Portal Transparência | Sistema externo | Fonte de dados de proteção social |
| LLM / IA | Sistema externo | Processamento do chat em linguagem natural |
