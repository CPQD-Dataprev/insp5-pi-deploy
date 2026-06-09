# Alta Disponibilidade, Autoscaling e Replicação

Guia de configurações e mudanças de código necessárias para operar o Observatório da Primeira Infância em alta disponibilidade com escala horizontal automática.

---

## Estado da Implementação

### ✅ Componentes Implementados

| Componente | Status | Implementação |
|------------|--------|---------------|
| **Infraestrutura** | | |
| EKS multi-node | ✅ | 2–4 nós em 2 AZs (us-east-1a, us-east-1b) |
| VPC Multi-AZ | ✅ | Subnets públicas e privadas em 2 AZs |
| RDS Multi-AZ | ✅ | `multi_az = true` — failover automático ~60s |
| Read replicas | ✅ | 1 replica cross-AZ para reads escaláveis |
| Redis replication | ✅ | Replication group com 2 nodes + failover |
| Cluster Autoscaler | ✅ | IRSA + node group tags configurados |
| ALB Ingress | ✅ | Internet-facing com health checks |
| **Código** | | |
| Read/write split | ✅ | `db.ts`: pools separados (primary 5, read 15) |
| Cache distribuído | ✅ | `cache.ts`: Redis + fallback node-cache |
| Connection pooling | ✅ | Timeouts, retry transiente, graceful shutdown |
| Health checks | ✅ | `/api/health` (liveness) + `/api/readiness` |
| Graceful shutdown | ✅ | DB + cache + SIGTERM handlers |
| **Kubernetes** | | |
| HPA memory metric | ✅ | `hpa.yaml`: CPU 70% + Memory 80% |
| PDB | ✅ | `pdb.yaml`: minAvailable 2 pods |
| Deployment | ✅ | 3 replicas + topology spread + probes |
| Ingress | ✅ | ALB annotations + SSL redirect |
| Secrets | ✅ | Template para RDS + Redis + API keys |

### 📋 Status: Pronto para Produção

Todos os gaps críticos de HA foram resolvidos. O sistema está preparado para:
- Failover automático de banco de dados (RDS Multi-AZ)
- Escala horizontal de pods (HPA com CPU + memória)
- Escala horizontal de nós (Cluster Autoscaler)
- Cache distribuído com fallback (Redis replication + degradação graciosa)
- Zero-downtime deploys (PDB + rolling updates)

---

## Arquitetura HA Alvo

```mermaid
flowchart TB
    subgraph INTERNET["Internet"]
        USERS["Usuários"]
    end

    subgraph AWS["AWS — Multi-AZ"]
        ALB["ALB<br/>(cross-zone)"]

        subgraph AZ1["AZ-1 (us-east-1a)"]
            NODE1["EKS Node 1"]
            POD1A["pi-app Pod 1"]
            POD1B["pi-app Pod 2"]
            RDS_PRIMARY["RDS Primary<br/>PostgreSQL 17<br/>(writes + reads)"]
            REDIS1["ElastiCache<br/>Redis Primary"]
        end

        subgraph AZ2["AZ-2 (us-east-1b)"]
            NODE2["EKS Node 2"]
            POD2A["pi-app Pod 3"]
            POD2B["pi-app Pod N"]
            RDS_STANDBY["RDS Standby<br/>(failover automático)"]
            RDS_READ["RDS Read Replica<br/>(queries pesadas)"]
            REDIS2["ElastiCache<br/>Redis Replica"]
        end

        PROXY["RDS Proxy<br/>(connection pooling<br/>+ failover transparente)"]

        CA["Cluster Autoscaler<br/>(2–6 nós)"]
        HPA["HPA<br/>(2–10 pods<br/>CPU 70% + Mem 80%)"]
        PDB["PDB<br/>(minAvailable: 1)"]
    end

    USERS --> ALB
    ALB --> POD1A & POD1B & POD2A & POD2B
    POD1A & POD1B & POD2A & POD2B -->|writes| PROXY
    POD1A & POD1B & POD2A & POD2B -->|heavy reads| RDS_READ
    PROXY --> RDS_PRIMARY
    RDS_PRIMARY -.->|replicação síncrona| RDS_STANDBY
    RDS_PRIMARY -.->|replicação assíncrona| RDS_READ
    POD1A & POD1B & POD2A & POD2B --> REDIS1
    REDIS1 -.->|replicação| REDIS2
    HPA -.->|escala pods| POD1A & POD2A
    CA -.->|escala nós| NODE1 & NODE2
    PDB -.->|protege| POD1A & POD2A
```

---

## 1. Banco de Dados — Replicação e Load Balancing

### 1.1 RDS Multi-AZ (failover automático)

O Multi-AZ mantém uma réplica **síncrona** em outra AZ. Em caso de falha do primary (crash, AZ down, manutenção), o failover é automático (~60s):

```mermaid
sequenceDiagram
    participant App as pi-app pods
    participant Proxy as RDS Proxy
    participant Primary as RDS Primary (AZ-1)
    participant Standby as RDS Standby (AZ-2)

    App->>Proxy: INSERT INTO saude.nascido_vivo...
    Proxy->>Primary: Forward write
    Primary->>Standby: Replicação síncrona
    Standby-->>Primary: ACK
    Primary-->>Proxy: Commit OK
    Proxy-->>App: Success

    Note over Primary: ❌ AZ-1 cai

    Proxy->>Standby: Failover automático (~60s)
    Note over Standby: Promovido a Primary
    App->>Proxy: SELECT * FROM indicadores...
    Proxy->>Standby: Forward (agora é o primary)
    Standby-->>App: Dados OK
```

**Terraform — habilitar Multi-AZ:**

```hcl
# infra/terraform/rds.tf
resource "aws_db_instance" "pi_postgres" {
  identifier          = "pi-postgres"
  engine              = "postgres"
  engine_version      = "17.2"
  instance_class      = "db.r6g.large"      # dedicado (não burstable)
  allocated_storage   = 100
  storage_type        = "gp3"
  storage_encrypted   = true

  multi_az            = true                  # ← HABILITAR

  db_name             = "primeira_infancia"
  username            = var.db_username
  password            = var.db_password

  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  deletion_protection          = true
  performance_insights_enabled = true
  monitoring_interval          = 60           # Enhanced Monitoring

  # Parâmetros otimizados para analytics
  parameter_group_name = aws_db_parameter_group.pi_pg17.name
}

resource "aws_db_parameter_group" "pi_pg17" {
  family = "postgres17"
  name   = "pi-postgres17"

  parameter {
    name  = "shared_buffers"
    value = "{DBInstanceClassMemory/4}"       # 25% da RAM
  }
  parameter {
    name  = "work_mem"
    value = "65536"                            # 64 MB
  }
  parameter {
    name  = "maintenance_work_mem"
    value = "524288"                           # 512 MB
  }
  parameter {
    name  = "effective_cache_size"
    value = "{DBInstanceClassMemory*3/4}"     # 75% da RAM
  }
  parameter {
    name  = "max_connections"
    value = "200"
  }
  parameter {
    name  = "random_page_cost"
    value = "1.1"                              # SSD (gp3)
  }
}
```

### 1.2 Read Replicas (load balancing de leitura)

Para queries pesadas (dashboards, mapas, segmentação), criar read replicas que recebem replicação **assíncrona** do primary:

```mermaid
flowchart LR
    subgraph WRITES["Escritas (ETL)"]
        ETL["CronJob ETL"]
    end

    subgraph READS["Leituras (API)"]
        POD1["Pod 1"]
        POD2["Pod 2"]
        POD3["Pod N"]
    end

    PRIMARY["RDS Primary<br/>(writes + reads leves)"]
    REPLICA["RDS Read Replica<br/>(queries pesadas)"]

    ETL -->|INSERT/UPDATE| PRIMARY
    PRIMARY -.->|replicação async<br/>~100ms lag| REPLICA
    POD1 & POD2 & POD3 -->|queries leves| PRIMARY
    POD1 & POD2 & POD3 -->|queries pesadas<br/>dashboards, mapas| REPLICA
```

**Terraform — criar read replica:**

```hcl
resource "aws_db_instance" "pi_read_replica" {
  identifier          = "pi-postgres-read"
  replicate_source_db = aws_db_instance.pi_postgres.identifier
  instance_class      = "db.r6g.large"
  storage_encrypted   = true

  # Read replica não precisa de Multi-AZ (não é crítica)
  multi_az            = false

  # Não precisa de backup (primary já tem)
  backup_retention_period = 0

  performance_insights_enabled = true
}
```

### 1.3 Código — Separar conexões de leitura e escrita

O código da aplicação precisa saber quando usar o primary e quando usar a replica:

```typescript
// app/src/lib/db.ts — VERSÃO HA

import { Pool } from "pg";

// Pool principal (escrita + leituras leves)
const primaryPool = new Pool({
  connectionString: process.env.DATABASE_URL,
  max: 5,                           // menos conexões no primary
  idleTimeoutMillis: 30000,
  connectionTimeoutMillis: 5000,
  statement_timeout: 30000,         // 30s max por query
});

// Pool de leitura (read replica — queries pesadas)
const readPool = new Pool({
  connectionString: process.env.DATABASE_READ_URL || process.env.DATABASE_URL,
  max: 15,                          // mais conexões para leitura
  idleTimeoutMillis: 30000,
  connectionTimeoutMillis: 5000,
  statement_timeout: 60000,         // 60s para queries pesadas
});

/**
 * Query no primary (escrita ou leitura leve).
 */
export async function query<T = Record<string, unknown>>(
  sql: string,
  params?: unknown[]
): Promise<T[]> {
  const { rows } = await primaryPool.query(sql, params);
  return rows as T[];
}

/**
 * Query na read replica (dashboards, mapas, segmentação).
 * Fallback para primary se replica não configurada.
 */
export async function queryRead<T = Record<string, unknown>>(
  sql: string,
  params?: unknown[]
): Promise<T[]> {
  const { rows } = await readPool.query(sql, params);
  return rows as T[];
}

// Graceful shutdown — fecha conexões ao receber SIGTERM
async function shutdown() {
  console.log("Shutting down DB pools...");
  await Promise.all([primaryPool.end(), readPool.end()]);
  process.exit(0);
}

process.on("SIGTERM", shutdown);
process.on("SIGINT", shutdown);

export default primaryPool;
```

**Uso nos queries:**

```typescript
// app/src/lib/queries.ts

import { query, queryRead } from "./db";

// Leitura pesada → read replica
export async function getIndicadoresSaude(cod: string) {
  return queryRead(`
    SELECT ano, total, peso_medio, baixo_peso, anomalias
    FROM indicadores.nascido_vivo_raca_sexo
    WHERE cod_municipio = $1
    ORDER BY ano
  `, [cod]);
}

// Leitura pesada → read replica
export async function getMapaEstadual(uf: string) {
  return queryRead(`
    SELECT m.cod_ibge, m.nome, m.lat, m.lon, ...
    FROM geo.municipio m
    JOIN indicadores.disparidade_raca_municipio d ON ...
    WHERE m.uf_sigla = $1
  `, [uf]);
}

// Busca simples → primary (rápida, não precisa de replica)
export async function searchMunicipios(term: string) {
  return query(`
    SELECT cod_ibge, nome, uf_sigla
    FROM geo.municipio
    WHERE nome ILIKE $1
    LIMIT 20
  `, [`%${term}%`]);
}
```

### 1.4 RDS Proxy (connection pooling + failover)

Com múltiplos pods, cada um com pool de 5–15 conexões, o total pode exceder `max_connections` do PostgreSQL. O RDS Proxy resolve isso:

```mermaid
flowchart LR
    POD1["Pod 1<br/>pool: 5 conn"] --> PROXY["RDS Proxy<br/>multiplexing<br/>200 → 50 conn reais"]
    POD2["Pod 2<br/>pool: 5 conn"] --> PROXY
    POD3["Pod 3<br/>pool: 5 conn"] --> PROXY
    PODN["Pod N<br/>pool: 5 conn"] --> PROXY
    PROXY --> RDS["RDS Primary<br/>max_connections: 200"]
```

**Terraform — criar RDS Proxy:**

```hcl
resource "aws_db_proxy" "pi_proxy" {
  name                   = "pi-postgres-proxy"
  engine_family          = "POSTGRESQL"
  role_arn               = aws_iam_role.rds_proxy.arn
  vpc_subnet_ids         = module.vpc.private_subnets
  vpc_security_group_ids = [aws_security_group.rds.id]

  auth {
    auth_scheme = "SECRETS"
    iam_auth    = "DISABLED"
    secret_arn  = aws_secretsmanager_secret.db_credentials.arn
  }

  idle_client_timeout     = 1800    # 30 min
  max_connections_percent = 80      # usa até 80% do max_connections do RDS
  max_idle_connections_percent = 50
}

resource "aws_db_proxy_default_target_group" "pi" {
  db_proxy_name = aws_db_proxy.pi_proxy.name

  connection_pool_config {
    max_connections_percent      = 80
    max_idle_connections_percent = 50
    connection_borrow_timeout    = 120
  }
}

resource "aws_db_proxy_target" "pi" {
  db_proxy_name          = aws_db_proxy.pi_proxy.name
  target_group_name      = "default"
  db_instance_identifier = aws_db_instance.pi_postgres.id
}
```

A aplicação aponta `DATABASE_URL` para o endpoint do proxy — o failover Multi-AZ se torna **transparente**:

```bash
# Sem proxy: endpoint muda durante failover (app precisa reconectar)
DATABASE_URL=postgresql://user:pass@pi-postgres.xxxx.rds.amazonaws.com:5432/db

# Com proxy: endpoint fixo, proxy gerencia failover
DATABASE_URL=postgresql://user:pass@pi-postgres-proxy.proxy-xxxx.rds.amazonaws.com:5432/db
```

### 1.5 Cálculo de conexões

| Cenário | Pods | Pool/pod | Total app | ETL | max_connections |
|---------|------|----------|-----------|-----|-----------------|
| Mínimo | 2 | 5+15 | 40 | 5 | 100 |
| Normal | 4 | 5+15 | 80 | 5 | 150 |
| Pico | 10 | 5+15 | 200 | 5 | 250 |

Com RDS Proxy (multiplexing), 200 conexões de app podem ser servidas com ~50 conexões reais ao PostgreSQL.

**Sem proxy**, usar `max_connections = 250` no parameter group e monitorar `pg_stat_activity`.

---

## 2. Cache Distribuído — Migrar de node-cache para Redis

### Problema atual

```mermaid
flowchart LR
    subgraph POD1["Pod 1"]
        NC1["node-cache<br/>São Paulo ✅<br/>Recife ✅"]
    end
    subgraph POD2["Pod 2"]
        NC2["node-cache<br/>São Paulo ❌<br/>Recife ❌"]
    end

    USER1["Req 1 → SP"] --> POD1
    USER2["Req 2 → SP"] --> POD2
    POD2 -->|cache miss!| DB["PostgreSQL"]

    style NC2 fill:#ff6666
```

Cada pod tem seu próprio `node-cache`. Após scale-up, novos pods começam com cache vazio → **thundering herd** no banco.

### Solução: Redis compartilhado

```mermaid
flowchart LR
    subgraph POD1["Pod 1"]
        APP1["Next.js"]
    end
    subgraph POD2["Pod 2"]
        APP2["Next.js"]
    end

    REDIS["ElastiCache Redis<br/>São Paulo ✅<br/>Recife ✅<br/>(compartilhado)"]

    USER1["Req 1 → SP"] --> POD1
    USER2["Req 2 → SP"] --> POD2
    POD1 -->|cache hit!| REDIS
    POD2 -->|cache hit!| REDIS

    style REDIS fill:#66cc66
```

**Código — migrar cache.ts:**

```typescript
// app/src/lib/cache.ts — VERSÃO HA

import { createClient, type RedisClientType } from "redis";

let redis: RedisClientType | null = null;

async function getRedis(): Promise<RedisClientType> {
  if (!redis) {
    redis = createClient({
      url: `redis://${process.env.REDIS_HOST || "localhost"}:${process.env.REDIS_PORT || "6379"}`,
      socket: {
        connectTimeout: 5000,
        reconnectStrategy: (retries) => Math.min(retries * 100, 5000),
      },
    });

    redis.on("error", (err) => console.error("Redis error:", err));
    await redis.connect();
  }
  return redis;
}

/**
 * Cache distribuído via Redis.
 * Fallback: executa a função sem cache se Redis indisponível.
 */
export async function cached<T>(
  key: string,
  ttlSeconds: number,
  fn: () => Promise<T>
): Promise<T> {
  try {
    const client = await getRedis();
    const hit = await client.get(key);
    if (hit) return JSON.parse(hit) as T;

    const result = await fn();
    // SET com TTL — não bloqueia a resposta
    client.setEx(key, ttlSeconds, JSON.stringify(result)).catch(() => {});
    return result;
  } catch {
    // Redis down → executa sem cache (degradação graciosa)
    return fn();
  }
}

/**
 * Invalidar cache por padrão (após refresh de views).
 */
export async function invalidatePattern(pattern: string): Promise<void> {
  try {
    const client = await getRedis();
    const keys = await client.keys(pattern);
    if (keys.length > 0) {
      await client.del(keys);
    }
  } catch {
    // Ignore — cache will expire naturally via TTL
  }
}

// Graceful shutdown
process.on("SIGTERM", async () => {
  if (redis) await redis.quit();
});
```

**Pontos importantes:**
- **Degradação graciosa** — se Redis cair, a app continua funcionando (sem cache, mais lenta)
- **Invalidação** — `invalidatePattern("indicadores:*")` após refresh de views materializadas
- **Serialização** — `JSON.stringify/parse` para armazenar objetos no Redis
- **Reconnect automático** — backoff exponencial em caso de queda

### ElastiCache com replicação

```hcl
# infra/terraform/elasticache.tf — VERSÃO HA

resource "aws_elasticache_replication_group" "pi_redis" {
  replication_group_id = "pi-redis"
  description          = "Redis HA para cache da API"
  engine               = "redis"
  engine_version       = "7.1"
  node_type            = "cache.t3.small"       # upgrade do micro
  port                 = 6379

  # Replicação Multi-AZ
  num_cache_clusters         = 2                 # 1 primary + 1 replica
  automatic_failover_enabled = true
  multi_az_enabled           = true

  # Manutenção
  maintenance_window    = "sun:05:00-sun:06:00"
  snapshot_window       = "04:00-05:00"
  snapshot_retention_limit = 3

  subnet_group_name  = aws_elasticache_subnet_group.pi.name
  security_group_ids = [aws_security_group.redis.id]
}
```

---

## 3. Autoscaling Horizontal — Configurações Completas

### 3.1 HPA com métricas de CPU e memória

```yaml
# infra/helm/pi-app/templates/hpa.yaml — VERSÃO COMPLETA

apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: {{ .Release.Name }}
  namespace: {{ .Values.namespace }}
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: {{ .Release.Name }}
  minReplicas: {{ .Values.hpa.minReplicas }}
  maxReplicas: {{ .Values.hpa.maxReplicas }}
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: 70
    - type: Resource
      resource:
        name: memory
        target:
          type: Utilization
          averageUtilization: 80
  behavior:
    scaleUp:
      stabilizationWindowSeconds: 30          # escalar rápido
      policies:
        - type: Pods
          value: 2                            # até +2 pods por vez
          periodSeconds: 60
        - type: Percent
          value: 100                          # ou dobrar
          periodSeconds: 60
      selectPolicy: Max
    scaleDown:
      stabilizationWindowSeconds: 300         # esperar 5 min antes de reduzir
      policies:
        - type: Percent
          value: 25                           # reduzir no máximo 25% por vez
          periodSeconds: 120
      selectPolicy: Min                       # escolher a redução menor
```

**Por que essas policies:**
- **Scale-up agressivo** — pico de tráfego precisa de resposta rápida (30s + até 2 pods)
- **Scale-down conservador** — evita flapping (5 min + máximo 25% por vez)
- `selectPolicy: Max` (up) = escala o máximo possível; `Min` (down) = reduz o mínimo possível

### 3.2 Pod Disruption Budget

```yaml
# infra/helm/pi-app/templates/pdb.yaml

apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: {{ .Release.Name }}-pdb
  namespace: {{ .Values.namespace }}
spec:
  minAvailable: 1
  selector:
    matchLabels:
      app: {{ .Release.Name }}
```

### 3.3 Topology Spread (distribuir pods entre AZs)

```yaml
# Dentro do template do Deployment
spec:
  template:
    spec:
      topologySpreadConstraints:
        - maxSkew: 1
          topologyKey: topology.kubernetes.io/zone
          whenUnsatisfiable: DoNotSchedule
          labelSelector:
            matchLabels:
              app: pi-app
```

Garante que os pods são distribuídos igualmente entre AZs — se AZ-1 cai, AZ-2 tem pods prontos.

### 3.4 Cluster Autoscaler (escalar nós)

```hcl
# infra/terraform/eks.tf — node group com escala automática

eks_managed_node_groups = {
  main = {
    instance_types = ["t3.large"]            # upgrade do medium
    min_size       = 2
    max_size       = 6                        # expandir de 4 para 6
    desired_size   = 2

    labels = {
      workload = "app"
    }
  }
}
```

Instalar o Cluster Autoscaler via Helm:

```bash
helm install cluster-autoscaler autoscaler/cluster-autoscaler \
  --namespace kube-system \
  --set autoDiscovery.clusterName=pi-eks-cluster \
  --set awsRegion=us-east-1 \
  --set extraArgs.scale-down-delay-after-add=5m \
  --set extraArgs.scale-down-unneeded-time=5m
```

### 3.5 Values.yaml atualizados

```yaml
# infra/helm/pi-app/values.yaml — VERSÃO HA

replicaCount: 2

image:
  repository: ""          # preencher com ECR
  tag: "latest"
  pullPolicy: IfNotPresent

resources:
  requests:
    memory: "384Mi"       # aumentar de 256Mi
    cpu: "250m"
  limits:
    memory: "768Mi"       # aumentar de 512Mi
    cpu: "1000m"          # aumentar de 500m

hpa:
  enabled: true
  minReplicas: 2
  maxReplicas: 10         # aumentar de 6
  targetCPUUtilizationPercentage: 70

probes:
  liveness:
    path: /api/health
    initialDelaySeconds: 15    # reduzir de 30
    periodSeconds: 20          # reduzir de 30 (detecção mais rápida)
    timeoutSeconds: 5          # reduzir de 10
    failureThreshold: 3
  readiness:
    path: /api/health
    initialDelaySeconds: 5     # reduzir de 10
    periodSeconds: 10          # reduzir de 15
    timeoutSeconds: 3          # reduzir de 5
    failureThreshold: 3
  startup:
    path: /api/health
    failureThreshold: 10
    periodSeconds: 5
```

---

## 4. Código Preparado para HA

### 4.1 Health check com detalhamento

O health check atual só verifica `SELECT 1`. Em HA, precisa reportar mais:

```typescript
// app/src/app/api/health/route.ts — VERSÃO HA

import { NextResponse } from "next/server";
import pool from "@/lib/db";

export async function GET() {
  const checks: Record<string, string> = {};
  let healthy = true;

  // Check 1: PostgreSQL primary
  try {
    const start = Date.now();
    await pool.query("SELECT 1");
    checks.database = `connected (${Date.now() - start}ms)`;
  } catch (e) {
    checks.database = `error: ${e instanceof Error ? e.message : "unknown"}`;
    healthy = false;
  }

  // Check 2: Redis (se configurado)
  if (process.env.REDIS_HOST) {
    try {
      const { getRedis } = await import("@/lib/cache");
      const client = await getRedis();
      const start = Date.now();
      await client.ping();
      checks.redis = `connected (${Date.now() - start}ms)`;
    } catch {
      checks.redis = "disconnected";
      // Redis down não é fatal — degradação graciosa
    }
  }

  // Check 3: Pool status
  checks.db_pool = `total=${pool.totalCount} idle=${pool.idleCount} waiting=${pool.waitingCount}`;

  return NextResponse.json(
    {
      status: healthy ? "healthy" : "unhealthy",
      checks,
      pod: process.env.HOSTNAME || "unknown",
      timestamp: new Date().toISOString(),
    },
    { status: healthy ? 200 : 503 }
  );
}
```

### 4.2 Graceful shutdown (SIGTERM handling)

Quando o Kubernetes escala down ou faz rolling update, envia SIGTERM. A app deve:
1. Parar de aceitar novas conexões
2. Finalizar requests em andamento
3. Fechar pools de DB e Redis
4. Sair com código 0

```typescript
// app/src/lib/shutdown.ts

import pool from "./db";

let isShuttingDown = false;

export function isTerminating(): boolean {
  return isShuttingDown;
}

async function gracefulShutdown(signal: string) {
  if (isShuttingDown) return;
  isShuttingDown = true;

  console.log(`[${signal}] Initiating graceful shutdown...`);

  // Aguardar requests em andamento (K8s dá 30s via terminationGracePeriodSeconds)
  await new Promise((resolve) => setTimeout(resolve, 5000));

  // Fechar pools
  try {
    await pool.end();
    console.log("DB pool closed");
  } catch (e) {
    console.error("Error closing DB pool:", e);
  }

  process.exit(0);
}

process.on("SIGTERM", () => gracefulShutdown("SIGTERM"));
process.on("SIGINT", () => gracefulShutdown("SIGINT"));
```

### 4.3 Readiness gate — não servir durante warmup

```typescript
// app/src/app/api/health/route.ts — adicionar ao GET:

// Não marcar como ready se estiver terminando
if (isTerminating()) {
  return NextResponse.json(
    { status: "terminating" },
    { status: 503 }
  );
}
```

### 4.4 Retry e circuit breaker no cliente DB

```typescript
// app/src/lib/db.ts — adicionar retry para queries

export async function queryWithRetry<T>(
  sql: string,
  params?: unknown[],
  maxRetries = 2
): Promise<T[]> {
  for (let attempt = 1; attempt <= maxRetries; attempt++) {
    try {
      const { rows } = await primaryPool.query(sql, params);
      return rows as T[];
    } catch (e: any) {
      const isTransient =
        e.code === "ECONNREFUSED" ||
        e.code === "ECONNRESET" ||
        e.code === "57P01" ||       // admin_shutdown (failover)
        e.code === "57P03" ||       // cannot_connect_now
        e.code === "08006";         // connection_failure

      if (isTransient && attempt < maxRetries) {
        console.warn(`DB query failed (attempt ${attempt}/${maxRetries}): ${e.code}`);
        await new Promise((r) => setTimeout(r, attempt * 1000));
        continue;
      }
      throw e;
    }
  }
  throw new Error("unreachable");
}
```

### 4.5 Invalidação de cache após ETL

Quando o ETL completa um refresh de views, o cache Redis deve ser limpo:

```python
# etl/refresh_views.py — adicionar ao final

import redis
import os

def invalidate_api_cache():
    """Limpar cache Redis após refresh de views materializadas."""
    redis_host = os.environ.get("REDIS_HOST")
    if not redis_host:
        return

    try:
        r = redis.Redis(host=redis_host, port=6379, decode_responses=True)
        keys = r.keys("indicadores:*") + r.keys("segmentacao:*") + r.keys("mapa:*")
        if keys:
            r.delete(*keys)
            print(f"Cache invalidado: {len(keys)} keys removidas")
    except Exception as e:
        print(f"Aviso: não foi possível limpar cache Redis: {e}")
```

---

## 5. ETL em Ambiente HA

### Concorrência de ETL

Em HA, o CronJob ETL pode rodar em qualquer nó. Cuidados:

| Problema | Solução |
|----------|---------|
| ETL duplicado | `concurrencyPolicy: Forbid` no CronJob |
| Lock de tabela durante refresh | `REFRESH MATERIALIZED VIEW` (sem CONCURRENTLY) em horário baixo |
| Conexões ETL competem com API | Pool separado: ETL max=5, API max=15 |
| Progress files em PVC | `ReadWriteOnce` — garante um pod ETL por vez |

### Refresh de views sem downtime

```sql
-- Opção 1: Refresh simples (bloqueia leituras brevemente ~2-5s)
REFRESH MATERIALIZED VIEW indicadores.nascido_vivo_raca_sexo;

-- Opção 2: Refresh CONCURRENTLY (requer índice único, sem bloqueio)
CREATE UNIQUE INDEX CONCURRENTLY idx_nv_raca_uniq
    ON indicadores.nascido_vivo_raca_sexo (cod_municipio, ano, raca_cor, sexo);
REFRESH MATERIALIZED VIEW CONCURRENTLY indicadores.nascido_vivo_raca_sexo;
```

A opção 2 é preferível em produção — a view continua servindo dados antigos enquanto o refresh acontece.

---

## 6. Status de Implementação

### ✅ Infraestrutura (Terraform) — IMPLEMENTADO

| Mudança | Arquivo | Status |
|---------|---------|--------|
| `multi_az = true` | `infra/terraform/rds.tf` | ✅ Implementado |
| Criar read replica | `infra/terraform/rds.tf` | ✅ Implementado |
| Replication group Redis | `infra/terraform/elasticache.tf` | ✅ Implementado (2 nodes) |
| Cluster Autoscaler IRSA | `infra/terraform/eks.tf` | ✅ IAM role + node tags |
| Outputs atualizados | `infra/terraform/outputs.tf` | ✅ Read replica, Redis reader |

### ✅ Kubernetes — IMPLEMENTADO

| Mudança | Arquivo | Status |
|---------|---------|--------|
| HPA com memory + behavior | `infra/k8s/hpa.yaml` | ✅ CPU 70% + Memory 80% |
| PDB minAvailable=2 | `infra/k8s/pdb.yaml` | ✅ Proteção contra drains |
| Deployment completo | `infra/k8s/deployment.yaml` | ✅ 3 replicas + topology spread |
| Probes robustas | `infra/k8s/deployment.yaml` | ✅ Liveness + readiness + startup |
| Ingress ALB | `infra/k8s/ingress.yaml` | ✅ SSL redirect + health checks |
| Secrets template | `infra/k8s/secrets.yaml` | ✅ RDS + Redis + API keys |
| Cluster Autoscaler | `infra/k8s/cluster-autoscaler.yaml` | ✅ Manifest + Helm guide |

### ✅ Código (App) — IMPLEMENTADO

| Mudança | Arquivo | Status |
|---------|---------|--------|
| Pools read/write separados | `app/src/lib/db.ts` | ✅ Primary 5, Read 15 |
| Cache distribuído Redis | `app/src/lib/cache.ts` | ✅ ioredis + fallback node-cache |
| Graceful shutdown | `app/src/lib/db.ts`, `cache.ts` | ✅ SIGTERM handlers |
| Health check completo | `app/src/app/api/health/route.ts` | ✅ DB + cache |
| Readiness probe | `app/src/app/api/readiness/route.ts` | ✅ Novo endpoint |
| Query retry transiente | `app/src/lib/db.ts` | ✅ Exponential backoff |
| Connection pooling | `app/src/lib/db.ts` | ✅ Timeouts + idle |
| Dependency ioredis | `app/package.json` | ✅ v5.4.1 |

### 📋 Próximos Passos (Deploy)

1. **Aplicar infraestrutura:**
   ```bash
   cd infra/terraform
   terraform apply  # Multi-AZ + read replica + Redis replication
   ```

2. **Criar secrets K8s:**
   ```bash
   kubectl create secret generic pi-secrets -n pi \
     --from-literal=postgres_host=$(terraform output -raw rds_host) \
     --from-literal=postgres_read_host=$(terraform output -raw rds_read_replica_host) \
     --from-literal=redis_host=$(terraform output -raw redis_endpoint)
   ```

3. **Deploy aplicação:**
   ```bash
   kubectl apply -f infra/k8s/
   ```

4. **Instalar Cluster Autoscaler:**
   ```bash
   helm install cluster-autoscaler autoscaler/cluster-autoscaler \
     --namespace kube-system \
     --set autoDiscovery.clusterName=pi-cluster \
     --set rbac.serviceAccount.annotations."eks\.amazonaws\.com/role-arn"=$(terraform output -raw cluster_autoscaler_role_arn)
   ```
