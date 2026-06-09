# Fluxo de Navegação do Usuário

## Jornada Completa — Nacional → Estadual → Municipal

```mermaid
flowchart TD
    START([Usuário acessa o sistema]) --> HOME[🏠 Home Page\nMapa Brasil + KPIs resumo\n4 eixos temáticos]

    HOME --> NAV{Navega para eixo}
    NAV -->|Saúde| SAUDE[📊 Viver com Saúde\nVisão Nacional]
    NAV -->|Educação| EDUC[🎓 Viver com Educação\nVisão Nacional]
    NAV -->|Direitos| DIR[⚖️ Viver com Direitos\nVisão Nacional]
    NAV -->|Dignidade| DIG[🤝 Viver com Dignidade\nVisão Nacional]
    NAV -->|Chat IA| CHAT[💬 Converse com os Dados\nChat em linguagem natural]
    NAV -->|Download| DL[📥 Download\nExport CSV/Excel]

    subgraph NACIONAL["🌍 Visão Nacional"]
        SAUDE --> N_S[Mapa BR coroplético\nSérie temporal 2015-2024\nKPIs: prematuridade · baixo peso\npré-natal · vacinação · internações]
        EDUC --> N_E[Cobertura creche/pré-escola\nGráfico evolução nacional\nDesagregação raça/cor]
        DIR --> N_D[Notificações SINAN\nDenúncias Disque 100\nSérie histórica]
        DIG --> N_B[Beneficiários NBF · BPC\nTotal absoluto e cobertura]
    end

    subgraph ESTADUAL["🗺️ Visão Estadual"]
        N_S & N_E & N_D & N_B -->|Clica estado no mapa| ESTADO[Seleciona UF]
        ESTADO --> E_S[Mapa UF com municípios\nSérie UF vs referência Brasil\nTop 10 municípios da UF\n?nivel=estadual&uf=XX]
    end

    subgraph MUNICIPAL["📍 Visão Municipal"]
        E_S -->|Busca município| BUSCA[Barra de busca\nAutocompletar por nome]
        E_S -->|Clica município no mapa| CLICK_MUN[Seleciona por cod_ibge_6]
        BUSCA & CLICK_MUN --> MUNIC[Painel Municipal\nGráfico 3 linhas: mun · UF · Brasil\nKPI grande em destaque\nCritérios de avaliação\n?nivel=municipal&cod=XXXXXX]
    end

    MUNIC -->|Exportar| DL
    MUNIC -->|Perguntar ao chat| CHAT
    CHAT -->|Drill-down no mapa| ESTADO
```

## Estados de Carregamento

```mermaid
stateDiagram-v2
    [*] --> Loading: Requisição iniciada
    Loading --> Success: Dados recebidos (200)
    Loading --> Error: Falha de rede ou 500
    Loading --> Empty: Dados retornam vazios
    Success --> Rendering: Processa dados
    Rendering --> Displayed: Componentes montados
    Error --> Retry: Usuário tenta novamente
    Retry --> Loading
    Empty --> EmptyState: Exibe "Dados não disponíveis\npara este município"
    Displayed --> [*]
    EmptyState --> [*]
```

## Navegação por URL Params

```mermaid
flowchart LR
    URL1["/viver-com-saude"] -->|"nivel=undefined"| V1[Visão Nacional\nMapa Brasil]
    URL2["/viver-com-saude?nivel=estadual&uf=SP"] -->|"nivel=estadual"| V2[Visão Estadual SP\nMapa SP com municípios]
    URL3["/viver-com-saude?nivel=municipal&cod=355030"] -->|"nivel=municipal"| V3[Visão Municipal\nSão Paulo SP]

    V1 -->|"Clica UF no mapa"| URL2
    V2 -->|"Seleciona município"| URL3
    V3 -->|"Volta ao estado"| URL2
    V2 -->|"Volta ao nacional"| URL1
```

## Ações Disponíveis por Visão

| Visão | Mapa | Gráfico | KPI | Export | Chat |
|-------|------|---------|-----|--------|------|
| Nacional | Coroplético BR por UF | Série 2015-2024 | 3-5 cartões | ✅ CSV/XLS | ✅ |
| Estadual | Coroplético UF por mun. | UF vs Brasil | Top 10 mun. | ✅ | ✅ |
| Municipal | Destaque no mapa UF | 3 linhas: mun/UF/BR | 1 KPI grande | ✅ | ✅ |
