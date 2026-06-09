# Deploy em Kubernetes — Guia de Escalabilidade e Alta Disponibilidade

Guia para deploy do Observatório da Primeira Infância em um cluster Kubernetes (AWS EKS ou equivalente), com foco em escalabilidade, resiliência e cuidados operacionais.

---

## Arquitetura Alvo

```mermaid
flowchart TB
    subgraph INTERNET["Internet"]
        USER["Usuários"]
    end

    subgraph AWS["AWS"]
        ALB["Application Load Balancer<br/>(Ingress Controller)"]

        subgraph EKS["EKS Cluster"]
            subgraph NS["namespace: pi"]
                ING["Ingress"]

                subgraph APP["Deployment: pi-app"]
                    direction LR
                    POD1["Pod 1"]
                    POD2["Pod 2"]
                    POD3["Pod N"]
                end

                SVC["Service: pi-app<br/>(ClusterIP)"]
                HPA["HPA<br/>min: 2 · max: 10<br/>CPU target: 70%"]
                PDB["PDB<br/>minAvailable: 1"]

                subgraph ETL["CronJob: pi-etl"]
                    ETL_POD["Pod ETL<br/>(schedule: daily)"]
                end

                CM["ConfigMap"]
                SEC["Secret"]
            end
        end

        RDS["RDS PostgreSQL 17<br/>Multi-AZ<br/>db.r6g.large"]
        ELAST["ElastiCache Redis<br/>cache.t3.micro"]
        ECR["ECR<br/>pi-app · pi-etl"]
        S3["S3<br/>Backups · Parquets"]
    end

    USER --> ALB --> ING --> SVC --> APP
    APP --> RDS
    APP --> ELAST
    ETL_POD --> RDS
    ETL_POD --> S3
    HPA -.->|auto-scale| APP
    PDB -.->|disruption budget| APP
```

---

## Componentes e Configuração

### 1. Deployment — Aplicação Next.js

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: pi-app
  namespace: pi
spec:
  replicas: 2                    # mínimo para HA
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0          # zero downtime
  selector:
    matchLabels:
      app: pi-app
  template:
    metadata:
      labels:
        app: pi-app
    spec:
      containers:
        - name: app
          image: <account>.dkr.ecr.<region>.amazonaws.com/pi-app:latest
          ports:
            - containerPort: 3000
          env:
            - name: DATABASE_URL
              valueFrom:
                secretKeyRef:
                  name: pi-secrets
                  key: database-url
            - name: REDIS_HOST
              valueFrom:
                configMapKeyRef:
                  name: pi-config
                  key: redis-host
            - name: NODE_ENV
              value: "production"
          resources:
            requests:
              cpu: 250m
              memory: 256Mi
            limits:
              cpu: 1000m
              memory: 512Mi
          readinessProbe:
            httpGet:
              path: /api/health
              port: 3000
            initialDelaySeconds: 10
            periodSeconds: 15
          livenessProbe:
            httpGet:
              path: /api/health
              port: 3000
            initialDelaySeconds: 30
            periodSeconds: 30
          startupProbe:
            httpGet:
              path: /api/health
              port: 3000
            failureThreshold: 10
            periodSeconds: 5
```

**Pontos de atenção:**
- `maxUnavailable: 0` garante zero downtime durante deploys
- `startupProbe` com threshold alto acomoda cold starts do Next.js
- `resources.requests` são usados pelo scheduler e HPA — dimensionar com base em profiling real
- `readinessProbe` remove pods do Service enquanto não estiverem prontos

### 2. Horizontal Pod Autoscaler (HPA)

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: pi-app-hpa
  namespace: pi
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: pi-app
  minReplicas: 2
  maxReplicas: 10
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
    scaleDown:
      stabilizationWindowSeconds: 300    # 5 min antes de reduzir
      policies:
        - type: Percent
          value: 25
          periodSeconds: 60
    scaleUp:
      stabilizationWindowSeconds: 30
      policies:
        - type: Pods
          value: 2
          periodSeconds: 60
```

**Pontos de atenção:**
- `minReplicas: 2` para HA (pelo menos 1 pod sobrevive a falha de nó)
- `scaleDown.stabilizationWindowSeconds: 300` evita flapping
- Considerar métricas customizadas (ex: latência P99) via Prometheus Adapter

### 3. Pod Disruption Budget (PDB)

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: pi-app-pdb
  namespace: pi
spec:
  minAvailable: 1
  selector:
    matchLabels:
      app: pi-app
```

Garante que sempre existe pelo menos 1 pod disponível durante manutenções (drain de nó, upgrades do cluster).

### 4. CronJob — ETL

```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: pi-etl
  namespace: pi
spec:
  schedule: "0 8 * * *"           # diário às 08:00
  concurrencyPolicy: Forbid       # não sobrepõe execuções
  successfulJobsHistoryLimit: 3
  failedJobsHistoryLimit: 5
  jobTemplate:
    spec:
      activeDeadlineSeconds: 43200   # 12h timeout máximo
      backoffLimit: 2
      template:
        spec:
          restartPolicy: OnFailure
          containers:
            - name: etl
              image: <account>.dkr.ecr.<region>.amazonaws.com/pi-etl:latest
              command: ["bash", "scripts/start_etl.sh"]
              env:
                - name: DATABASE_URL
                  valueFrom:
                    secretKeyRef:
                      name: pi-secrets
                      key: database-url
                - name: PORTAL_TRANSPARENCIA_API_KEY
                  valueFrom:
                    secretKeyRef:
                      name: pi-secrets
                      key: portal-api-key
              resources:
                requests:
                  cpu: 500m
                  memory: 1Gi
                limits:
                  cpu: 2000m
                  memory: 4Gi
              volumeMounts:
                - name: etl-data
                  mountPath: /app/temp
                - name: etl-logs
                  mountPath: /app/logs
          volumes:
            - name: etl-data
              persistentVolumeClaim:
                claimName: pi-etl-data
            - name: etl-logs
              persistentVolumeClaim:
                claimName: pi-etl-logs
```

**Pontos de atenção:**
- `concurrencyPolicy: Forbid` — impede que um novo job inicie enquanto o anterior roda
- `activeDeadlineSeconds: 43200` — timeout de 12h (SIH download pode levar horas)
- PVCs necessários para progress files e parquets intermediários (dados sobrevivem a restarts do pod)
- `backoffLimit: 2` — retry automático em caso de OOMKilled ou falha transitória

### 5. Secrets

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: pi-secrets
  namespace: pi
type: Opaque
data:
  database-url: <base64>          # postgresql://user:pass@rds-endpoint:5432/db
  portal-api-key: <base64>        # chave do Portal Transparência
```

**Recomendações de segurança:**
- Usar **AWS Secrets Manager** + **External Secrets Operator** em produção
- Nunca commitar secrets no repositório
- Rotacionar credenciais periodicamente
- Usar IAM roles para pods (IRSA) quando possível

### 6. ConfigMap

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: pi-config
  namespace: pi
data:
  redis-host: "pi-redis.xxxxxx.0001.use1.cache.amazonaws.com"
  redis-port: "6379"
  node-env: "production"
  log-level: "info"
```

### 7. Ingress

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: pi-ingress
  namespace: pi
  annotations:
    kubernetes.io/ingress.class: alb
    alb.ingress.kubernetes.io/scheme: internet-facing
    alb.ingress.kubernetes.io/target-type: ip
    alb.ingress.kubernetes.io/healthcheck-path: /api/health
    alb.ingress.kubernetes.io/ssl-redirect: "443"
    alb.ingress.kubernetes.io/certificate-arn: <acm-cert-arn>
spec:
  rules:
    - host: observatorio.exemplo.gov.br
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: pi-app
                port:
                  number: 3000
```

---

## Persistent Volumes para ETL

O ETL precisa de armazenamento persistente para:

| Dados | Motivo | Tamanho estimado |
|-------|--------|-----------------|
| Progress files (JSON) | Retomar execuções após restart | < 1 MB |
| Parquets intermediários | SIH, SIM, SINASC downloads | ~20 GB |
| PySUS cache | Evitar re-download de DBC | ~5 GB |
| Logs | Auditoria e debug | ~500 MB |

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: pi-etl-data
  namespace: pi
spec:
  accessModes:
    - ReadWriteOnce
  storageClassName: gp3
  resources:
    requests:
      storage: 50Gi
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: pi-etl-logs
  namespace: pi
spec:
  accessModes:
    - ReadWriteOnce
  storageClassName: gp3
  resources:
    requests:
      storage: 5Gi
```

**Atenção:** `ReadWriteOnce` limita a um pod por vez — OK para CronJob com `concurrencyPolicy: Forbid`. Se precisar de acesso simultâneo, usar EFS (`ReadWriteMany`).

---

## Banco de Dados (RDS)

### Configuração recomendada

| Parâmetro | Valor | Justificativa |
|-----------|-------|---------------|
| Engine | PostgreSQL 17 | Compatibilidade com migrations |
| Instance | `db.r6g.large` (2 vCPU, 16 GB) | 43M+ registros, views materializadas |
| Storage | gp3, 100 GB, 3000 IOPS | Pico de I/O durante ETL |
| Multi-AZ | Sim | Alta disponibilidade |
| Backup retention | 7 dias | Point-in-time recovery |
| Parameter group | `shared_buffers=4GB`, `work_mem=64MB` | Otimizado para analytics |

### Connection Pooling

Com múltiplos pods acessando o banco, é essencial usar connection pooling:

**Opção 1: PgBouncer como sidecar**

```yaml
# Dentro do template do Deployment pi-app
containers:
  - name: pgbouncer
    image: bitnami/pgbouncer:latest
    env:
      - name: POSTGRESQL_HOST
        value: "rds-endpoint"
      - name: PGBOUNCER_POOL_MODE
        value: "transaction"
      - name: PGBOUNCER_MAX_CLIENT_CONN
        value: "200"
      - name: PGBOUNCER_DEFAULT_POOL_SIZE
        value: "20"
    ports:
      - containerPort: 6432
```

**Opção 2: RDS Proxy (gerenciado)**

- Sem manutenção
- IAM authentication
- Failover automático
- Custo adicional (~$0.015/vCPU/hora)

**Recomendação:** Para este projeto, **RDS Proxy** é preferível pela simplicidade. O custo é baixo para 2-10 pods.

### Cuidados com ETL em K8s

1. **ETL não deve competir com a API por conexões** — usar pool separado ou limitar `max_connections` do ETL
2. **Refresh de views materializadas** bloqueia leitura brevemente — agendar em horário de baixo tráfego
3. **Transações longas** (ETL) podem bloquear autovacuum — manter transações curtas (per-UF)

---

## Cache (ElastiCache Redis)

### Configuração recomendada

| Parâmetro | Valor |
|-----------|-------|
| Engine | Redis 7 |
| Node type | `cache.t3.micro` (para início) |
| Cluster mode | Desabilitado (single-node OK para cache) |
| Persistence | Sem (cache apenas) |

### Uso atual e planejado

| Cenário | Atual | K8s |
|---------|-------|-----|
| Cache de API | node-cache (process-local) | Redis (compartilhado entre pods) |
| Invalidação | Restart do pod | `FLUSHDB` ou TTL |
| Sessões | Não usa | Redis sessions (se necessário) |

**Atenção:** Com múltiplos pods, `node-cache` causa inconsistência — cada pod tem seu próprio cache. Migrar para Redis em K8s.

---

## Monitoramento e Observabilidade

### Health Checks

A API expõe `/api/health` que verifica:
- Conexão com PostgreSQL
- Resposta em < 5s

### Métricas recomendadas

```mermaid
flowchart LR
    subgraph Sources["Fontes de Métricas"]
        APP["Next.js<br/>(latência, erros)"]
        PG["PostgreSQL<br/>(conexões, queries)"]
        K8S["Kubernetes<br/>(CPU, memória, restarts)"]
        ETL_M["ETL<br/>(duração, registros)"]
    end

    subgraph Stack["Stack de Observabilidade"]
        PROM["Prometheus"]
        GRAF["Grafana"]
        CW["CloudWatch"]
        ALERT["AlertManager"]
    end

    APP & PG & K8S & ETL_M --> PROM
    PROM --> GRAF
    PROM --> ALERT
    K8S --> CW
```

### Alertas recomendados

| Alerta | Condição | Severidade |
|--------|----------|-----------|
| Pod restart loop | `kube_pod_container_status_restarts_total > 5` (15 min) | Critical |
| API latência alta | `p99 > 5s` (5 min) | Warning |
| DB conexões esgotando | `pg_stat_activity > 80% max_connections` | Critical |
| ETL CronJob falhou | `kube_job_status_failed > 0` | Warning |
| Disco PVC > 85% | `kubelet_volume_stats_used_bytes / total > 0.85` | Warning |
| Pods abaixo do mínimo | `kube_deployment_status_replicas_available < 2` | Critical |

---

## Checklist de Deploy

### Pré-deploy

- [ ] Construir e publicar imagens no ECR (`pi-app`, `pi-etl`)
- [ ] Aplicar Terraform para criar infraestrutura AWS (VPC, EKS, RDS, ElastiCache)
- [ ] Configurar kubectl para o cluster EKS
- [ ] Criar namespace `pi`
- [ ] Criar Secrets (`database-url`, `portal-api-key`)
- [ ] Criar ConfigMap (`redis-host`, etc.)
- [ ] Criar PVCs para ETL

### Deploy

- [ ] Aplicar migrations no RDS (via job ou manualmente)
- [ ] Deploy via Helm: `helm install pi-app infra/helm/pi-app/`
- [ ] Verificar pods: `kubectl get pods -n pi`
- [ ] Verificar health: `kubectl exec -n pi <pod> -- curl localhost:3000/api/health`
- [ ] Configurar Ingress com certificado SSL
- [ ] Executar ETL inicial (pode levar horas)

### Pós-deploy

- [ ] Configurar HPA e PDB
- [ ] Habilitar CloudWatch Container Insights
- [ ] Configurar alertas
- [ ] Agendar CronJob ETL
- [ ] Validar dados: comparar contagens com ambiente anterior
- [ ] Testar failover: `kubectl delete pod <pod>` — verificar continuidade

---

## Scaling — Dimensionamento

### Vertical (recursos por pod)

| Componente | CPU (request/limit) | Memória (request/limit) | Notas |
|------------|---------------------|------------------------|-------|
| pi-app | 250m / 1000m | 256Mi / 512Mi | Next.js é leve; SSR pesa mais |
| pi-etl | 500m / 2000m | 1Gi / 4Gi | Downloads em paralelo consomem memória |
| pgbouncer | 100m / 250m | 64Mi / 128Mi | Se sidecar |

### Horizontal (quantidade de pods)

| Carga | Pods app | Pods ETL | RDS |
|-------|----------|----------|-----|
| Desenvolvimento | 1 | 1 (manual) | db.t3.medium |
| Produção normal | 2–3 | 1 (CronJob) | db.r6g.large |
| Pico (publicação) | 5–10 | 1 | db.r6g.xlarge |

### Sinais para escalar

- **CPU > 70% sustained** → HPA adiciona pods automaticamente
- **Latência P99 > 3s** → verificar queries, considerar cache Redis
- **Conexões DB > 80%** → adicionar PgBouncer ou RDS Proxy
- **OOMKilled** → aumentar memory limits
- **ETL > 12h** → paralelizar scripts por fonte (já suportado pelo start_etl.sh)

---

## Troubleshooting

### Pod em CrashLoopBackOff

```bash
kubectl logs -n pi <pod> --previous    # logs do crash anterior
kubectl describe pod -n pi <pod>       # eventos e condições
```

Causas comuns:
- `DATABASE_URL` incorreto no Secret
- RDS security group não permite tráfego do EKS
- Porta incorreta no healthcheck

### ETL CronJob não completa

```bash
kubectl get jobs -n pi                  # ver status
kubectl logs -n pi job/pi-etl-xxxx     # ver logs
kubectl describe job -n pi pi-etl-xxxx # ver eventos
```

Causas comuns:
- PVC não montado (progress files perdidos → reprocessamento infinito)
- Timeout da API externa (SISVAN: 35 min/UF)
- OOMKilled — aumentar memory limit para o pod ETL

### Conexão com RDS recusada

```bash
# Verificar security groups
aws rds describe-db-instances --query 'DBInstances[].VpcSecurityGroups'

# Testar conectividade do pod
kubectl exec -n pi <pod> -- pg_isready -h <rds-endpoint> -p 5432
```

Causas comuns:
- Security group do RDS não inclui o CIDR do EKS
- Subnet do pod não tem route para subnet do RDS
- Credenciais expiradas (se usando IAM auth)
