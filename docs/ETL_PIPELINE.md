# Pipeline ETL — Arquitetura e Padrões

Documentação técnica do pipeline de extração, transformação e carga (ETL) do Observatório da Primeira Infância.

---

## Visão Geral

O pipeline é composto por **51 scripts Python** independentes que seguem três princípios: **idempotência**, **incrementalidade** e **resiliência**. Cada script é responsável por uma fonte de dados específica e pode ser executado isoladamente ou orquestrado pelo `start_etl.sh`.

```mermaid
flowchart TB
    subgraph ORQUESTRADOR["start_etl.sh (cron diário)"]
        direction TB
        CHECK["Verificar estado<br/>do banco e progress files"]
        DECIDE["Identificar gaps:<br/>quais fontes/anos faltam?"]
        LAUNCH["Lançar scripts em<br/>background (nohup)"]
    end

    subgraph SCRIPTS["Scripts ETL (paralelos)"]
        S1["download_sinasc_historico.py<br/>DATASUS FTP → Parquet"]
        S2["load_pni_api.py<br/>RNDS API → DB"]
        S3["load_sisvan_historico.py<br/>e-SUS API → DB"]
        S4["load_nbf_historico.py<br/>Portal Transparência → DB"]
        S5["load_disque100_historico.py<br/>Dados Abertos CSV → DB"]
    end

    subgraph COMMON["common.py — Módulo Compartilhado"]
        CONN["get_conn()<br/>Context manager<br/>auto-commit/rollback"]
        FONTE["get_fonte_id()<br/>Resolução de fonte_id"]
        CONFIG["DB_CONFIG<br/>Via env vars"]
    end

    subgraph DB["PostgreSQL"]
        TABLES["Tabelas fato<br/>(ON CONFLICT DO UPDATE)"]
        VIEWS["Views materializadas<br/>(refresh após carga)"]
    end

    CHECK --> DECIDE --> LAUNCH
    LAUNCH --> S1 & S2 & S3 & S4 & S5
    S1 & S2 & S3 & S4 & S5 --> COMMON
    COMMON --> TABLES
    TABLES --> VIEWS
```

---

## Os Três Princípios

### 1. Idempotência

> *"Executar o mesmo script N vezes produz o mesmo resultado que executá-lo 1 vez."*

**Implementação:** Todas as inserções usam `INSERT ... ON CONFLICT DO UPDATE SET`:

```python
SQL = """
    INSERT INTO saude.cobertura_vacinal
        (cod_municipio, ano, cod_vacina, doses_aplicadas, cobertura_pct, fonte_id)
    VALUES (%s, %s, %s, %s, %s, %s)
    ON CONFLICT (cod_municipio, ano, cod_vacina) DO UPDATE SET
        doses_aplicadas = EXCLUDED.doses_aplicadas,
        cobertura_pct   = EXCLUDED.cobertura_pct
"""
```

**Garantias:**
- Não cria registros duplicados mesmo se executado repetidamente
- Atualiza dados existentes com a versão mais recente
- Permite re-executar cargas após correções no script sem limpeza manual
- Cada tabela possui uma constraint `UNIQUE` ou `PRIMARY KEY` composta que serve como chave natural de idempotência

**Chaves naturais por tabela:**

| Tabela | Chave de idempotência |
|--------|----------------------|
| `cobertura_vacinal` | `(cod_municipio, ano, cod_vacina)` |
| `beneficios_municipio_ano` | `(cod_municipio, ano, programa)` |
| `censo_escolar_municipio_ano` | `(cod_municipio, ano)` |
| `violencia_municipio_ano` | `(cod_municipio, ano)` |
| `sisvan_municipio_ano` | `(cod_municipio, ano, fase_vida_codigo)` |

Para tabelas de microdados (`nascido_vivo`, `obito_infantil`, `internacao_infantil`), a idempotência é garantida por **delete-then-insert por ano/UF**:

```python
cur.execute("DELETE FROM saude.nascido_vivo WHERE ano = %s AND cod_municipio_res LIKE %s",
            (ano, f"{cod_uf}%"))
# ... seguido de INSERT em lote
```

---

### 2. Incrementalidade

> *"O script carrega apenas o que ainda não existe no banco."*

```mermaid
flowchart TD
    START["Script inicia"] --> LOAD_PROGRESS["Carregar progress.json<br/>(se existe)"]
    LOAD_PROGRESS --> LOOP["Para cada UF × ANO"]
    LOOP --> CHECK{"progress[UF_ANO] > 0?"}
    CHECK -->|Sim| SKIP["Pular<br/>(já processado)"]
    CHECK -->|Não ou = 0| FETCH["Buscar dados<br/>(API/FTP)"]
    FETCH --> TRANSFORM["Transformar<br/>(filtrar 0-6 anos, mapear códigos)"]
    TRANSFORM --> UPSERT["INSERT ... ON CONFLICT<br/>(per-UF transaction)"]
    UPSERT --> SAVE["Atualizar progress.json<br/>(registros inseridos)"]
    SAVE --> LOOP
    SKIP --> LOOP
    LOOP -->|Todas UFs processadas| END["Fim"]
```

#### Mecanismos de detecção de gaps

O sistema usa três mecanismos complementares:

**A) Progress files (JSON)**

Cada script mantém um arquivo JSON que registra o resultado de cada UF/ano processado:

```json
// logs/pni_api_progress.json
{
    "2023_AC": 8432,    // 8432 doses inseridas → pular
    "2023_SP": 0,       // 0 doses → reprocessar!
    "2024_AC": 0,       // ainda não processado → processar
    "2024_AL": 33058    // já processado → pular
}
```

Regra: **valor > 0 = concluído** | **valor = 0 = reprocessar** | **chave ausente = processar**

Scripts que usam progress files:
- `load_pni_api.py` / `fix_pni_2023_zeros.py` / `fix_pni_2024.py`
- `load_sisvan_historico.py`
- `load_nbf_historico.py`
- `load_bpc_historico.py`

**B) Queries ao banco**

O orquestrador `start_etl.sh` consulta o banco para determinar completude:

```bash
# SIM: quantos anos distintos existem?
SIM_YEARS=$(docker exec $PG psql -U pi_user -d primeira_infancia -t -c \
    "SELECT COUNT(DISTINCT ano) FROM saude.obito_infantil")

# Se < 10, iniciar download/carga dos anos faltantes
if [ "${SIM_YEARS:-0}" -lt 10 ]; then
    nohup python3 etl/download_sim_historico.py &
fi
```

**C) Verificação de arquivo em disco**

Scripts de download verificam se o parquet intermediário já existe:

```python
# download_sih_historico.py
out_uf = OUT_DIR / f"SIH_{year}_{uf}.parquet"
if out_uf.exists() and out_uf.stat().st_size > 1000:
    log(f"    {uf}/{year}: já existe ({out_uf.stat().st_size//1024}KB), pulando")
    return True
```

---

### 3. Resiliência

> *"O script sobrevive a falhas de rede, timeouts e reinicializações."*

#### Retry com backoff exponencial

```python
for attempt in range(1, MAX_RETRIES + 1):
    try:
        response = urllib.request.urlopen(url, timeout=TIMEOUT)
        return json.loads(response.read())
    except Exception as e:
        wait = attempt * 10  # 10s, 20s, 30s, 40s, 50s
        log(f"    attempt {attempt}/{MAX_RETRIES} failed: {e}. Waiting {wait}s...")
        time.sleep(wait)
log(f"    FAIL after {MAX_RETRIES} attempts")
```

#### Processamento por UF (granularidade fina)

Cada UF é processada e **inserida no banco independentemente**. Se SP falha, as 26 outras UFs já inseridas não são perdidas:

```python
for uf in UFS:
    try:
        records, doses = aggregate_uf(uf, valid_muns)
        if doses > 0:
            with get_conn() as conn:
                # INSERT per-UF (transação isolada)
                insert_batch(conn, records)
                # Salvar progresso imediatamente
                progress[f"{ano}_{uf}"] = doses
                save_progress(progress)
    except Exception as e:
        log(f"    ERRO {uf}: {e}")
        continue  # Próxima UF
```

**Contraste com o antipadrão (bug original):** O `load_pni_api.py` original acumulava TODOS os UFs de um ano em memória e só inseria no final. Se falhasse na última UF, perdia todo o trabalho. Os scripts `fix_*` corrigiram isso.

#### Parquets intermediários

Downloads grandes (SIH: ~100MB/UF) são salvos em disco antes da carga:

```
temp/sih_historico/
├── SIH_2015_AC.parquet    # 6 MB
├── SIH_2015_AL.parquet    # 24 MB
├── SIH_2015_BA.parquet    # 108 MB  ← download demorou 8 min
├── SIH_2015_CE.parquet    # 66 MB
└── ...
```

Se o processo morrer, o download não precisa ser refeito — o script detecta o arquivo existente e pula.

#### Timeout configurável

APIs lentas (SISVAN: ~35 min/UF, RNDS: ~5 min/UF) usam timeouts generosos:

```python
TIMEOUT = 120  # segundos (padrão: 60)
MAX_RETRIES = 5
```

---

## Módulo Compartilhado (`common.py`)

Todos os scripts ETL importam `common.py` para conexão ao banco e utilitários:

```python
from common import get_conn, get_fonte_id

# Conexão via context manager — auto-commit/rollback
with get_conn() as conn:
    fonte_id = get_fonte_id(conn, "SINASC")
    cur = conn.cursor()
    cur.executemany(SQL, batch)
```

### Configuração

A conexão é configurada inteiramente via variáveis de ambiente:

```python
DB_CONFIG = {
    "host":     os.environ.get("POSTGRES_HOST", "localhost"),
    "port":     int(os.environ.get("POSTGRES_PORT", "5432")),
    "dbname":   os.environ.get("POSTGRES_DB", "primeira_infancia"),
    "user":     os.environ.get("POSTGRES_USER", "pi_user"),
    "password": os.environ.get("POSTGRES_PASSWORD", "..."),
}

# Alternativa: connection string completa (para RDS, K8s, etc.)
DATABASE_URL = os.environ.get("DATABASE_URL")
```

---

## Orquestrador (`start_etl.sh`)

Script Bash que roda via cron e gerencia o ciclo de vida de todos os pipelines.

### Fluxo de execução

```mermaid
flowchart TD
    CRON["Cron trigger<br/>(diário 08:00)"] --> PG_CHECK["Verificar PostgreSQL<br/>health check (3 min timeout)"]
    PG_CHECK -->|OK| SCAN["Escanear completude<br/>de cada fonte no DB"]
    PG_CHECK -->|Fail| EXIT["Abortar com log"]

    SCAN --> GAP{"Gaps<br/>encontrados?"}
    GAP -->|Não| DONE["Nada a fazer<br/>Log: tudo completo"]
    GAP -->|Sim| DEDUP["Verificar se script<br/>já está rodando (pgrep)"]

    DEDUP -->|Já rodando| SKIP_LOG["Log: processo ativo"]
    DEDUP -->|Não rodando| LAUNCH["nohup python3 script.py &<br/>Log PID"]

    LAUNCH --> NEXT["Próxima fonte"]
    SKIP_LOG --> NEXT
    NEXT --> GAP
```

### Pipelines gerenciados

| Pipeline | Trigger (condição) | Script |
|----------|-------------------|--------|
| SIM download | `COUNT(DISTINCT ano) < 10` | `download_sim_historico.py` |
| SIM load | `COUNT(DISTINCT ano) < 10` (DB) | `load_sim_historico.py` |
| SINASC download | `COUNT(DISTINCT ano) < 10` | `download_sinasc_historico.py` |
| SIH download | `< 7 parquets anuais` | `download_sih_historico.py` |
| SIH load | `COUNT(DISTINCT ano) < 7` (DB) | `load_sih_historico.py` |
| PNI API | `UFs com 0 doses` (progress.json) | `fix_pni_2023_zeros.py`, `fix_pni_2024.py` |
| SISVAN API | `COUNT(DISTINCT ano) < 3` | `load_sisvan_historico.py` |
| NBF | `COUNT(DISTINCT ano) < 8` | `load_nbf_historico.py` |
| BPC | `COUNT(DISTINCT ano) < 5` | `load_bpc_historico.py` |
| Censo Escolar | `< 7 ZIPs` em disco | `load_censo_escolar_historico.py` |
| Disque 100 | `< 3 semestres` (DB) | `load_disque100_historico.py` |

### Proteções

- **Idempotência de execução:** `pgrep -f script.py` impede lançar duplicatas
- **Logging centralizado:** `logs/startup_etl.log` com timestamps e PIDs
- **Health check:** aguarda até 3 minutos pelo PostgreSQL antes de iniciar

---

## Anatomia de um Script ETL

Usando `load_nbf_historico.py` como exemplo representativo:

```mermaid
flowchart TD
    A["1. Importar common.py"] --> B["2. Definir constantes<br/>(API URL, anos, rate limit)"]
    B --> C["3. Carregar progress.json"]
    C --> D["4. Carregar municípios válidos<br/>(SELECT cod_ibge_6 FROM geo.municipio)"]
    D --> E["5. Loop: ANO × MÊS"]

    E --> F{"progress[key] > 0?"}
    F -->|Sim| G["Pular"]
    F -->|Não| H["6. Chamar API<br/>(com retry + backoff)"]

    H --> I["7. Transformar resposta<br/>(filtrar, mapear códigos)"]
    I --> J["8. Upsert no banco<br/>(executemany + ON CONFLICT)"]
    J --> K["9. Salvar progress.json"]
    K --> E

    G --> E
    E -->|Fim| L["10. Log resumo final"]
```

### Padrão de código

```python
#!/usr/bin/env python3
"""ETL: Bolsa Família (NBF) via Portal Transparência API."""

import os, json, time
from common import get_conn, get_fonte_id

# Constantes
ANOS = range(2015, 2025)
PROGRESS_FILE = os.path.join(os.environ.get("ETL_LOG_DIR", "logs"), "nbf_progress.json")
API_KEY = os.environ.get("PORTAL_TRANSPARENCIA_API_KEY", "...")
RATE_LIMIT = 0.15  # 150ms entre requests

# SQL idempotente
SQL = """
    INSERT INTO protecao_social.beneficios_municipio_ano (cod_municipio, ano, programa, ...)
    VALUES (%s, %s, 'NBF', ...)
    ON CONFLICT (cod_municipio, ano, programa) DO UPDATE SET ...
"""

def load_progress():
    if os.path.exists(PROGRESS_FILE):
        return json.load(open(PROGRESS_FILE))
    return {}

def save_progress(p):
    json.dump(p, open(PROGRESS_FILE, "w"), indent=2)

def fetch_api(url, retries=5, timeout=60):
    for attempt in range(1, retries + 1):
        try:
            # ... request com timeout
            return data
        except Exception as e:
            time.sleep(attempt * 10)
    return None

def main():
    progress = load_progress()
    with get_conn() as conn:
        municipios = load_municipios(conn)
        fonte_id = get_fonte_id(conn, "NBF")

    for ano in ANOS:
        for mes in range(1, 13):
            key = f"{ano}_{mes:02d}"
            if progress.get(key, 0) > 0:
                continue  # já processado

            data = fetch_api(build_url(ano, mes))
            if not data:
                continue

            records = transform(data, municipios, ano, fonte_id)

            with get_conn() as conn:  # transação por mês
                cur = conn.cursor()
                cur.executemany(SQL, records)

            progress[key] = len(records)
            save_progress(progress)

if __name__ == "__main__":
    main()
```

---

## Tratamento de Particularidades por Fonte

### PNI RNDS API — Schema changes entre anos

A API RNDS mudou nomes de campos entre 2023 e 2024:

| Campo | 2023 | 2024 |
|-------|------|------|
| Vacina | `sg_vacina` | `sigla_vacina` |
| Idade | `idade_paciente` | `numero_idade_paciente` |
| BCG dose primária | código `1` | código `9` |
| Pneumocócica | `PNEUMO10` | `VPC10` |

Resultado: o script genérico (`load_pni_api.py`) retornava **0 doses** para todos os UFs de 2024. Correção: scripts dedicados por ano (`fix_pni_2023_zeros.py`, `fix_pni_2024.py`) com mapeamentos específicos.

### SIH — Download per-UF

O download do SIH via PySUS acumula todos os dados de um UF/ano em memória (até 8M registros para BA). Solução:

1. Cada UF é salva como parquet individual: `SIH_2015_BA.parquet`
2. Somente após TODOS os 27 UFs de um ano serem baixados, o script combina em `SIH_2015.parquet`
3. O script de carga (`load_sih_historico.py`) lê o parquet combinado

### SISVAN — API extremamente lenta

A API do e-SUS para SISVAN leva ~35 minutos por UF. O script processa 27 UFs × N anos sequencialmente. Com progress files, pode ser interrompido e retomado a qualquer momento.

### Disque 100 — Sem código IBGE antes de 2023

Os CSVs de 2020-2022 não contêm código IBGE do município (apenas nome). Como a resolução por nome é ambígua (mesmo nome em UFs diferentes), apenas dados de 2023+ são carregados em nível municipal.

---

## Logs e Monitoramento

### Estrutura de logs

```
logs/
├── startup_etl.log               # Orquestrador — o que foi iniciado e quando
├── fix_pni_2023_zeros.log         # Stdout/stderr de cada script
├── fix_pni_2024.log
├── sih_download.log
├── sisvan_historico.log
├── pni_api_progress.json          # Progress files (UF → doses)
├── sisvan_historico_progress.json
├── nbf_progress.json
└── bpc_progress.json
```

### Formato de log

```
2026-05-28 17:38:00  BA/2015: 8,231,445 AIHs (108MB)
2026-05-28 17:43:00  CE/2015: 4,521,231 AIHs (66MB)
    attempt 1/5 failed: HTTP Error 502. Waiting 10s...
    attempt 2/5 failed: Connection reset. Waiting 20s...
    330,000 registros processados, 26,034 doses D1 infantis
```

### Verificar status dos processos

```bash
# Processos ETL rodando
ps aux | grep -E "load_|download_|fix_" | grep python

# Progresso do PNI
python3 -c "
import json
d = json.load(open('logs/pni_api_progress.json'))
zeros = [k for k, v in d.items() if v == 0]
print(f'UFs pendentes: {len(zeros)} — {zeros}')
"

# Cobertura no banco
docker exec postgres psql -U pi_user -d primeira_infancia -c \
    "SELECT 'SINASC', COUNT(DISTINCT ano) FROM saude.nascido_vivo
     UNION ALL
     SELECT 'SIM', COUNT(DISTINCT ano) FROM saude.obito_infantil;"
```

---

## Adicionando uma Nova Fonte de Dados

1. **Criar migration** em `db/migrations/V0XX__nova_fonte.sql` com a tabela e índices
2. **Criar script** em `etl/load_nova_fonte.py` seguindo o padrão:
   - Importar `common.py`
   - Definir SQL com `ON CONFLICT DO UPDATE`
   - Implementar progress file
   - Processar per-UF ou per-ano com retry
3. **Adicionar ao orquestrador** em `scripts/start_etl.sh` com condição de trigger
4. **Registrar fonte** em `dim.fonte_dado`: `INSERT INTO dim.fonte_dado (sigla, nome, orgao) VALUES (...)`
5. **Criar view materializada** (se necessário) em `indicadores.*`
6. **Adicionar DAG no Airflow** (produção) — ver [`docs/ORQUESTRACAO_ETL.md`](ORQUESTRACAO_ETL.md)
